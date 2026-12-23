# =====================================================================
# Suma a la tabla de GBIF las observaciones del proyecto de iNaturalist
# "Fauna atropellada en carreteras de Honduras" que no llegan a GBIF.
#
# A GBIF solo pasan las de grado de investigación con licencia abierta.
# Aquí entran todas las del proyecto, sin repetir las que ya están.
#
# Uso: ejecute antes descargar_atropellos_honduras.R, y después este
# archivo. Crea atropellos_honduras_completo.csv, que usa el mapa.
# =====================================================================

# ---- 1. Paquetes y opciones -----------------------------------------
paquetes <- c("jsonlite", "dplyr", "readr", "stringr")
faltan <- setdiff(paquetes, rownames(installed.packages()))
if (length(faltan) > 0) install.packages(faltan)
invisible(lapply(paquetes, library, character.only = TRUE))

proyecto        <- 16004  # inaturalist.org/projects/fauna-atropellada-en-carreteras-de-honduras
archivo_gbif    <- "atropellos_honduras_gbif.csv"
archivo_salida  <- "atropellos_honduras_completo.csv"

# ---- 2. Leer iNaturalist --------------------------------------------
consultar <- function(filtro) {
  url <- paste0("https://api.inaturalist.org/v1/observations?", filtro,
                "&per_page=200&locale=es&order_by=id&order=asc")
  for (intento in 1:4) {
    r <- try(fromJSON(url, simplifyVector = FALSE), silent = TRUE)
    if (!inherits(r, "try-error")) break
    Sys.sleep(5 * intento)
  }
  if (inherits(r, "try-error")) stop("iNaturalist no respondió: ", url)
  Sys.sleep(1) # iNaturalist pide no pasar de una consulta por segundo
  r$results
}

# NULL o texto vacío pasan a NA
val <- function(x) if (is.null(x) || identical(x, "")) NA_character_ else
  format(x, scientific = FALSE, digits = 12, trim = TRUE)

a_fila <- function(o) {
  t <- o$taxon
  coord <- if (is.null(o$location)) c(NA, NA) else str_split_1(o$location, ",")
  # Atributo 17 de iNaturalist = vivo o muerto (18 = vivo, 19 = muerto)
  estado <- unlist(lapply(o$annotations, function(a)
    if (a$controlled_attribute_id == 17) a$controlled_value_id))
  licencia <- val(o$license_code)
  # Solo se usan fotos con licencia Creative Commons, y con su crédito
  imagen <- if (length(o$photos) > 0) o$photos[[1]] else NULL
  foto_libre <- !is.null(imagen) && str_detect(coalesce(val(imagen$license_code), ""), "^cc")
  tibble(
    id = val(o$id),
    nombre_comun = val(t$preferred_common_name),
    foto = if (foto_libre) str_replace(imagen$url, "/square\\.", "/small.") else NA_character_,
    foto_credito = if (foto_libre) val(imagen$attribution) else NA_character_,
    calidad = val(o$quality_grade),
    grupo_inat = val(t$iconic_taxon_name),
    reino_animal = 1 %in% unlist(t$ancestor_ids),
    occurrenceID = paste0("https://www.inaturalist.org/observations/", val(o$id)),
    species = if (!is.null(t) && t$rank_level <= 10) word(t$name, 1, 2) else NA_character_,
    scientificName = val(t$name),
    taxonRank = toupper(val(t$rank)),
    eventDate = val(o$observed_on),
    decimalLatitude = coord[1], decimalLongitude = coord[2],
    coordinateUncertaintyInMeters = val(o$public_positional_accuracy),
    coordenadas_ocultas = as.character(isTRUE(o$obscured)),
    verbatimLocality = val(o$place_guess),
    vitality = if (18 %in% estado) "alive" else if (19 %in% estado) "dead" else NA_character_,
    # Sin licencia abierta no se copia la nota; queda el enlace al original
    occurrenceRemarks = if (is.na(licencia)) NA_character_ else val(o$description),
    recordedBy = coalesce(val(o$user$name), val(o$user$login)),
    license = coalesce(licencia, "todos los derechos reservados")
  )
}

message("Descargando el proyecto de iNaturalist...")
del_proyecto <- list()
ultimo <- 0
repeat {
  pagina <- consultar(paste0("project_id=", proyecto, "&id_above=", ultimo))
  if (length(pagina) == 0) break
  del_proyecto <- c(del_proyecto, pagina)
  ultimo <- val(pagina[[length(pagina)]]$id)
}
del_proyecto <- bind_rows(lapply(del_proyecto, a_fila))
message("Observaciones en el proyecto: ", nrow(del_proyecto))

# ---- 3. Unir con GBIF sin duplicar ----------------------------------
gbif <- read_csv(archivo_gbif, show_col_types = FALSE,
                 col_types = cols(.default = col_character())) |>
  mutate(id = str_match(occurrenceID, "inaturalist\\.org/observations/(\\d+)")[, 2])

# Nombre común y foto de los registros de GBIF que vienen de iNaturalist
otros <- setdiff(na.omit(gbif$id), del_proyecto$id)
bloques <- split(otros, ceiling(seq_along(otros) / 100))
detalles <- lapply(bloques, function(b) {
  bind_rows(lapply(consultar(paste0("id=", paste(b, collapse = ","))), a_fila))
})
detalles <- bind_rows(c(unname(detalles), list(del_proyecto))) |>
  select(id, nombre_comun, foto, foto_credito, calidad)

gbif <- gbif |>
  left_join(detalles, by = "id", na_matches = "never",
            relationship = "many-to-one") |>
  mutate(fuente = "GBIF")

nuevas <- del_proyecto |>
  filter(!id %in% gbif$id, reino_animal, coalesce(vitality, "") != "alive") |>
  mutate(fuente = "Solo iNaturalist", certeza = "confirmado",
         evidencia = "proyecto", class = grupo_inat,
         year = str_sub(eventDate, 1, 4))

message("Fuera por no ser animal, no estar identificadas o estar vivas: ",
        sum(!del_proyecto$id %in% c(gbif$id, nuevas$id)))

completo <- bind_rows(gbif, nuevas) |>
  # Misma especie, día y lugar (~1 km): puede ser el mismo animal
  group_by(species, dia = str_sub(eventDate, 1, 10),
           round(as.numeric(decimalLatitude), 2),
           round(as.numeric(decimalLongitude), 2)) |>
  mutate(posible_duplicado = as.character(
    n() > 1 & !is.na(species) & !is.na(dia) & !is.na(decimalLatitude))) |>
  ungroup() |>
  select(fuente, certeza, evidencia, posible_duplicado, coordenadas_ocultas,
         calidad, species, nombre_comun, scientificName, class, taxonRank,
         eventDate, year, decimalLatitude, decimalLongitude,
         coordinateUncertaintyInMeters, stateProvince, verbatimLocality,
         locality, vitality, occurrenceRemarks, recordedBy, license,
         occurrenceID, enlace_gbif, foto, foto_credito) |>
  arrange(certeza, class, species, eventDate)

# ---- 4. Guardar y resumir -------------------------------------------
write_excel_csv(completo, archivo_salida, na = "")
message("Guardado: ", normalizePath(archivo_salida), " (", nrow(completo), " registros)")
print(count(completo, fuente, certeza))
