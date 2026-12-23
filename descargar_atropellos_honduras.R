# =====================================================================
# Fauna atropellada en Honduras: descarga desde GBIF con R
#
# GBIF no tiene un campo "atropellado". El script encuentra los registros
# por dos pistas:
#   1) Pertenecen a un proyecto de fauna atropellada de iNaturalist
#      (GBIF guarda esos proyectos en la columna projectId).
#   2) Las notas del observador (occurrenceRemarks) mencionan un atropello.
#
# Cada registro queda con una columna "certeza":
#   confirmado  = está en un proyecto de atropellos, o la nota dice que fue
#                 atropellado o que estaba muerto sobre la carretera
#   por_revisar = animal muerto en una carretera o calle, sin causa clara
#
# Uso: abra este archivo en RStudio y pulse "Source". Tarda 1 o 2 minutos.
# No hace falta cuenta de GBIF, salvo para la descarga con DOI (paso 6).
# =====================================================================

# ---- 1. Paquetes y opciones -----------------------------------------
paquetes <- c("rgbif", "dplyr", "readr", "stringr")
faltan <- setdiff(paquetes, rownames(installed.packages()))
if (length(faltan) > 0) install.packages(faltan)
invisible(lapply(paquetes, library, character.only = TRUE))

pais         <- "HN"
archivo_csv  <- "atropellos_honduras_gbif.csv"
descarga_doi <- FALSE  # TRUE = pedir también la descarga oficial con DOI
maximo       <- 10000  # registros por término; el script avisa si se supera

# GBIF busca palabras exactas: "atropellado" no encuentra "atropellada", y
# varias palabras juntas se buscan sueltas. Por eso van de una en una.
# Las palabras generales (muerto, dead...) se filtran en el paso 3.
terminos <- c("atropellado", "atropellada", "atropellados", "atropelladas",
              "atropello", "atropellamiento", "roadkill", "DOR", "runover",
              "arrollado", "arrollada", "aplastado", "aplastada",
              "muerto", "muerta", "muertos", "muertas", "dead")

# ---- 2. Descargar los candidatos ------------------------------------
buscar <- function(termino) {
  for (intento in 1:4) {
    r <- try(occ_search(country = pais, search = termino, limit = maximo),
             silent = TRUE)
    if (!inherits(r, "try-error")) break
    Sys.sleep(5 * intento)
  }
  # Mejor detenerse que entregar datos incompletos sin avisar
  if (inherits(r, "try-error")) stop("GBIF no respondió para: ", termino)
  if (r$meta$count > maximo) {
    warning("'", termino, "' tiene ", r$meta$count, " registros; suba 'maximo'.")
  }
  message(sprintf("  %-16s %5d registros", termino, r$meta$count))
  if (is.null(r$data)) return(NULL)
  r$data |>
    select(where(\(x) !is.list(x))) |>
    mutate(across(everything(), as.character))
}

message("Buscando en GBIF...")
candidatos <- lapply(terminos, buscar) |>
  bind_rows() |>
  distinct(key, .keep_all = TRUE) |>
  filter(kingdom == "Animalia")

# Columnas que se conservan; si GBIF no devuelve alguna, se crea vacía
columnas <- c("key", "occurrenceID", "species", "scientificName", "class",
              "order", "family", "taxonRank", "iucnRedListCategory",
              "eventDate", "year", "month", "day",
              "decimalLatitude", "decimalLongitude",
              "coordinateUncertaintyInMeters", "informationWithheld",
              "stateProvince", "verbatimLocality", "locality", "vitality",
              "occurrenceRemarks", "projectId", "recordedBy",
              "institutionCode", "basisOfRecord", "datasetKey", "license",
              "issues")
for (col in setdiff(columnas, names(candidatos))) candidatos[[col]] <- NA_character_

# ---- 3. Clasificar --------------------------------------------------
rx <- function(...) regex(paste(c(...), collapse = "|"), ignore_case = TRUE)

proyecto_atropellos <- rx("projects/[^|]*fauna-atropellada",
                          "projects/[^|]*roadkill")
nota_atropello <- rx("atropell", "road[ -]?kill", "road[ -]killed",
                     "killed on (the )?road", "run[ -]?over",
                     "dead on (the |a )?(\\w+ )?(road|highway)", "\\bDOR\\b",
                     "muert[oa]s? (en|sobre) (la|una) (carretera|calle)",
                     "arrollad", "crushed (by|under) a (car|truck|vehicle)",
                     "(aplastad|pas[oó]).{0,20}(carro|auto|veh[ií]culo|carretera)")
# Otra causa, un animal vivo que come un atropellado, o "casi me atropello con ella"
nota_otra_causa <- rx("me atropell", "killed by (local|farmer|the worker|cat|feral)",
                      "feeding on", "comiendo", "doesn't seem a car")
via <- rx("carretera", "\\bcalle\\b", "\\broad\\b", "highway", "autopista")
muerto <- rx("muert", "\\bdead\\b")
# Grupos en los que basta que la dirección mencione una carretera
terrestres <- c("Amphibia", "Squamata", "Testudines", "Crocodylia",
                "Aves", "Mammalia")

atropellos <- candidatos |>
  mutate(
    nota   = coalesce(occurrenceRemarks, ""),
    lugar  = paste(coalesce(verbatimLocality, ""), coalesce(locality, "")),
    vivo   = coalesce(vitality, "") == "alive",
    muerto_ok = coalesce(vitality, "") == "dead" | str_detect(nota, muerto),
    en_proyecto = str_detect(coalesce(projectId, ""), proyecto_atropellos),
    en_nota     = str_detect(nota, nota_atropello),
    otra_causa  = str_detect(nota, nota_otra_causa),
    certeza = case_when(
      vivo & !en_nota                                       ~ NA,
      otra_causa & !en_proyecto                             ~ NA,
      otra_causa                                            ~ "por_revisar",
      en_proyecto | en_nota                                 ~ "confirmado",
      muerto_ok & str_detect(nota, via)                     ~ "por_revisar",
      vitality == "dead" & class %in% terrestres &
        str_detect(lugar, via)                              ~ "por_revisar"
    ),
    evidencia = case_when(
      en_proyecto & en_nota ~ "proyecto y nota",
      en_proyecto           ~ "proyecto",
      en_nota               ~ "nota",
      TRUE                  ~ "muerto en vía"
    )
  ) |>
  filter(!is.na(certeza))

# ---- 4. Limpiar -----------------------------------------------------
atropellos <- atropellos |>
  mutate(across(c(decimalLatitude, decimalLongitude,
                  coordinateUncertaintyInMeters), as.numeric),
         across(c(year, month, day), as.integer),
         # iNaturalist desplaza la ubicación de las especies amenazadas
         coordenadas_ocultas = str_detect(coalesce(informationWithheld, ""),
                                          rx("coordinate"))) |>
  # Misma especie, día y lugar (~1 km): puede ser el mismo animal
  group_by(species, eventDate_dia = str_sub(eventDate, 1, 10),
           round(decimalLatitude, 2), round(decimalLongitude, 2)) |>
  mutate(posible_duplicado = n() > 1 & !is.na(species) &
           !is.na(decimalLatitude)) |>
  ungroup() |>
  mutate(enlace_gbif = paste0("https://www.gbif.org/occurrence/", key)) |>
  select(certeza, evidencia, posible_duplicado, coordenadas_ocultas,
         all_of(columnas), enlace_gbif) |>
  arrange(certeza, class, species, eventDate)

# ---- 5. Guardar y resumir -------------------------------------------
write_excel_csv(atropellos, archivo_csv, na = "")  # abre bien en Excel

message("\nGuardado: ", normalizePath(archivo_csv))
print(count(atropellos, certeza, evidencia))
print(count(filter(atropellos, certeza == "confirmado"), class, sort = TRUE))
print(count(filter(atropellos, certeza == "confirmado"), species, sort = TRUE),
      n = 15)

# ---- 6. Opcional: descarga oficial con DOI, para citar --------------
# Necesita una cuenta gratuita de gbif.org. Guarde sus datos una sola vez con
# usethis::edit_r_environ() (GBIF_USER, GBIF_PWD, GBIF_EMAIL), reinicie R y
# cambie descarga_doi a TRUE. No escriba su contraseña en este archivo.
if (descarga_doi) {
  pedido <- occ_download(pred_in("gbifId", atropellos$key), format = "DWCA")
  occ_download_wait(pedido)
  occ_download_get(pedido, overwrite = TRUE)
  print(gbif_citation(pedido))
}
