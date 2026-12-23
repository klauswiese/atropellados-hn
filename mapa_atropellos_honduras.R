# =====================================================================
# Mapa interactivo de fauna atropellada en Honduras
#
# Lee la tabla que crea agregar_inaturalist.R y guarda un mapa
# en HTML que se abre en cualquier navegador (con internet para el fondo).
#
# Uso: abra este archivo en RStudio, desde la misma carpeta que la tabla,
# y pulse "Source". El mapa también aparece en el panel Viewer.
# =====================================================================

# ---- 1. Paquetes y opciones -----------------------------------------
paquetes <- c("leaflet", "dplyr", "readr", "stringr", "htmltools",
              "htmlwidgets", "rmarkdown")
faltan <- setdiff(paquetes, rownames(installed.packages()))
if (length(faltan) > 0) install.packages(faltan)
invisible(lapply(setdiff(paquetes, "rmarkdown"), library, character.only = TRUE))

archivo_csv  <- "atropellos_honduras_completo.csv"
archivo_mapa <- "index.html"  # nombre que GitHub Pages abre por defecto

colores <- c("Reptiles" = "#257de0", "Mamíferos" = "#f47230",
             "Aves" = "#00b894", "Anfibios, insectos y otros" = "#666666")

# ---- 2. Preparar los datos ------------------------------------------
datos <- read_csv(archivo_csv, show_col_types = FALSE,
                  col_types = cols(.default = col_character())) |>
  mutate(across(c(decimalLatitude, decimalLongitude,
                  coordinateUncertaintyInMeters), as.numeric)) |>
  mutate(
    grupo = case_when(
      class %in% c("Squamata", "Testudines", "Crocodylia", "Reptilia") ~ "Reptiles",
      class == "Mammalia" ~ "Mamíferos",
      class == "Aves"     ~ "Aves",
      TRUE                ~ "Anfibios, insectos y otros"
    ),
    # Cada registro va en una sola capa
    capa = case_when(
      coordenadas_ocultas == "TRUE" |
        coalesce(coordinateUncertaintyInMeters, 0) > 5000 ~ "Ubicación aproximada",
      certeza == "por_revisar"      ~ "Por revisar",
      TRUE                          ~ grupo
    )
  )

sin_coordenadas <- sum(is.na(datos$decimalLatitude) | is.na(datos$decimalLongitude))
if (sin_coordenadas > 0) message("Sin coordenadas, fuera del mapa: ", sin_coordenadas)
datos <- filter(datos, !is.na(decimalLatitude), !is.na(decimalLongitude))

# ---- 3. Ventana de cada punto ---------------------------------------
fila <- function(titulo, valor) {
  ifelse(is.na(valor) | valor == "", "",
         paste0("<br><b>", titulo, ":</b> ", htmlEscape(valor)))
}
enlace <- function(url, texto) {
  ifelse(str_detect(coalesce(url, ""), "^https?://"),
         paste0("<a href='", htmlEscape(url, attribute = TRUE),
                "' target='_blank' rel='noopener'>", texto, "</a>"), "")
}

datos <- datos |>
  mutate(
    nombre = coalesce(species, scientificName),
    precision = if_else(is.na(coordinateUncertaintyInMeters), NA_character_,
                        paste0("± ", round(coordinateUncertaintyInMeters), " m")),
    identificacion = case_when(
      calidad == "research" ~ "Grado de investigación",
      calidad == "needs_id" ~ "Sin confirmar por otras personas",
      calidad == "casual"   ~ "Sin verificar"
    ),
    ventana = paste0(
      if_else(is.na(foto), "",
              paste0("<img src='", htmlEscape(foto, attribute = TRUE),
                     "' loading='lazy' alt='Foto de la observación' ",
                     "style='height:160px;max-width:100%;object-fit:cover;display:block'>",
                     "<span style='font-size:10px;color:#666666'>",
                     htmlEscape(foto_credito), "</span><br>")),
      if_else(is.na(nombre_comun), "",
              paste0("<b style='font-size:14px'>", htmlEscape(nombre_comun), "</b><br>")),
      "<i style='font-size:14px'>", htmlEscape(nombre), "</i>",
      fila("Grupo", grupo),
      fila("Fecha", str_sub(eventDate, 1, 10)),
      fila("Lugar", coalesce(verbatimLocality, locality, stateProvince)),
      fila("Precisión", precision),
      fila("Identificación", identificacion),
      fila("Certeza", if_else(certeza == "confirmado", "Confirmado", "Por revisar")),
      if_else(posible_duplicado == "TRUE",
              "<br><b>Posible duplicado</b> (misma especie, día y zona)", ""),
      fila("Nota", str_trunc(occurrenceRemarks, 300)),
      fila("Observador", recordedBy),
      "<br>", if_else(is.na(enlace_gbif), "",
                      paste0(enlace(enlace_gbif, "Ver en GBIF"), " &nbsp; ")),
      if_else(str_detect(coalesce(occurrenceID, ""), "inaturalist"),
              enlace(occurrenceID, "Ver en iNaturalist"), "")
    ),
    etiqueta = paste0(coalesce(nombre_comun, nombre), " (", coalesce(str_sub(eventDate, 1, 10), "sin fecha"), ")")
  )

# ---- 4. Mapa --------------------------------------------------------
capas <- c(names(colores), "Por revisar", "Ubicación aproximada")

# El nombre de cada capa lleva su símbolo y su número: sirve de leyenda
rotulo <- function(capa) {
  color <- if (capa %in% names(colores)) colores[[capa]] else "#666666"
  relleno <- if (capa %in% names(colores)) color else "transparent"
  linea <- if (capa == "Ubicación aproximada") "dashed" else "solid"
  paste0("<span style='display:inline-block;width:9px;height:9px;border-radius:50%;",
         "border:2px ", linea, " ", color, ";background:", relleno,
         ";margin:0 5px 0 2px'></span>", capa, " (", sum(datos$capa == capa), ")")
}
rotulos <- vapply(capas, rotulo, "")

mapa <- leaflet() |>
  # Fondos sin clave de API. OpenStreetMap exige saber desde qué página se
  # piden, así que solo carga en una web (GitHub Pages) o en RStudio.
  addTiles("https://tile.openstreetmap.org/{z}/{x}/{y}.png",
           attribution = paste0("&copy; <a href='https://www.openstreetmap.org/",
                                "copyright'>OpenStreetMap contributors</a>"),
           options = tileOptions(maxZoom = 19), group = "Calles") |>
  addProviderTiles(providers$Esri.WorldImagery, group = "Satélite") |>
  fitBounds(min(datos$decimalLongitude), min(datos$decimalLatitude),
            max(datos$decimalLongitude), max(datos$decimalLatitude))

for (capa_i in capas) {
  d <- filter(datos, capa == capa_i)
  if (nrow(d) == 0) next
  confirmada <- capa_i %in% names(colores)
  color_i <- unname(colores[d$grupo])
  mapa <- addCircleMarkers(
    mapa, data = d, lng = ~decimalLongitude, lat = ~decimalLatitude,
    group = rotulos[[capa_i]], radius = 6,
    # Confirmado: relleno con borde blanco. Los demás: solo el borde.
    color = if (confirmada) "#ffffff" else color_i,
    weight = if (confirmada) 1.5 else 2.5, opacity = 1,
    dashArray = if (capa_i == "Ubicación aproximada") "3 3" else NULL,
    fillColor = if (confirmada) color_i else "#ffffff",
    fillOpacity = if (confirmada) 0.9 else 0.5,
    popup = ~ventana, label = ~etiqueta
  )
}

titulo <- tags$div(
  style = "font:14px sans-serif;color:#191919;max-width:240px",
  tags$b("Fauna atropellada en Honduras"), tags$br(),
  tags$span(style = "font-size:12px;color:#666666",
            paste0(nrow(datos), " registros de GBIF e iNaturalist. Los puntos muestran dónde ",
                   "se reportó, no dónde ocurre más."))
)

mapa <- mapa |>
  addControl(titulo, position = "bottomleft") |>
  addScaleBar(position = "bottomright", options = scaleBarOptions(imperial = FALSE)) |>
  addLayersControl(
    baseGroups = c("Calles", "Satélite"),
    overlayGroups = unname(rotulos[capas %in% datos$capa]),
    options = layersControlOptions(collapsed = FALSE)
  ) |>
  # iNaturalist desplaza estos puntos hasta unos 30 km: empiezan apagados
  hideGroup(rotulos[["Ubicación aproximada"]]) |>
  # Si se abre el archivo con doble clic, empezar con la imagen satelital
  onRender("function(el) {
    if (location.protocol === 'file:') {
      el.querySelectorAll('.leaflet-control-layers-base input')[1].click();
    }
  }")

# ---- 5. Guardar -----------------------------------------------------
# Un solo archivo si está pandoc (RStudio ya lo trae); si no, con carpeta
un_archivo <- rmarkdown::pandoc_available()
saveWidget(mapa, archivo_mapa, selfcontained = un_archivo,
           title = "Fauna atropellada en Honduras")
if (!un_archivo) message("Sin pandoc: comparta también la carpeta ",
                         "index_files")
message("Guardado: ", normalizePath(archivo_mapa))
if (interactive()) print(mapa)
