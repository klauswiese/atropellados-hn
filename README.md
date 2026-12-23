# Fauna atropellada en Honduras

Mapa interactivo de registros de fauna atropellada en Honduras publicados en [GBIF](https://www.gbif.org), hecho con R.

**[Ver el mapa](https://klauswiese.github.io/atropellados-hn/)**

## Archivos

| Archivo | Contenido |
|---|---|
| `index.html` | Mapa interactivo |
| `atropellos_honduras_gbif.csv` | Tabla con 226 registros: 205 confirmados y 21 por revisar |
| `descargar_atropellos_honduras.R` | Descarga y clasifica los registros de GBIF |
| `mapa_atropellos_honduras.R` | Genera el mapa a partir de la tabla |

Para actualizar todo, ejecute primero `descargar_atropellos_honduras.R` y después `mapa_atropellos_honduras.R`.

## Cómo se identifican los atropellos

GBIF no tiene un campo para esto. Un registro es **confirmado** si pertenece a un proyecto de fauna atropellada de iNaturalist, o si la nota del observador dice que fue atropellado o que estaba muerto sobre la carretera. Queda **por revisar** si el animal estaba muerto junto a una vía, sin causa clara.

## Limitaciones

- A GBIF solo llegan las observaciones de iNaturalist con grado de investigación y licencia abierta, así que faltan atropellos.
- El esfuerzo de observación es desigual entre años y lugares. El mapa muestra dónde se reportó, no dónde ocurre más.
- Seis registros tienen la ubicación desplazada hasta unos 30 km por iNaturalist (columna `coordenadas_ocultas`).

## Fuentes y licencias

Datos consultados en GBIF.org el 23 de diciembre de 2026:

- iNaturalist contributors, iNaturalist (2026). iNaturalist Research-grade Observations. https://doi.org/10.15468/ab3s5x
- Pandelis G (2023). UTA Reptiles. University of Texas-Arlington. https://doi.org/10.15468/mlehrb
- Spencer C (2026). MVZ Herp Collection (Arctos). Museum of Vertebrate Zoology. https://doi.org/10.15468/pi1mts
- Mertz W, Ludt W, Clardy T, Robson S, Camacho N (2026). LACM Vertebrate Collection. Natural History Museum of Los Angeles County. https://doi.org/10.15468/77rmwd

Cada registro conserva su propia licencia en la columna `license` (CC0, CC BY o CC BY-NC). La mayoría es CC BY-NC, que no permite uso comercial.

Fondos del mapa: © OpenStreetMap contributors; imagen satelital de Esri y sus proveedores.
