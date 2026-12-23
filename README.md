# Fauna atropellada en Honduras

Mapa interactivo de registros de fauna atropellada en Honduras publicados en [GBIF](https://www.gbif.org) y en el proyecto de iNaturalist [Fauna atropellada en carreteras de Honduras](https://www.inaturalist.org/projects/fauna-atropellada-en-carreteras-de-honduras), hecho con R.

**[Ver el mapa](https://klauswiese.github.io/atropellados-hn/)**

## Archivos

| Archivo | Contenido |
|---|---|
| `index.html` | Mapa interactivo |
| `atropellos_honduras_completo.csv` | Tabla del mapa: 547 registros (226 de GBIF y 321 solo de iNaturalist) |
| `atropellos_honduras_gbif.csv` | Solo GBIF: 226 registros, 205 confirmados y 21 por revisar |
| `descargar_atropellos_honduras.R` | Descarga y clasifica los registros de GBIF |
| `agregar_inaturalist.R` | Suma las observaciones de iNaturalist que no están en GBIF |
| `mapa_atropellos_honduras.R` | Genera el mapa a partir de la tabla |

Para actualizar todo, ejecute en este orden `descargar_atropellos_honduras.R`, `agregar_inaturalist.R` y `mapa_atropellos_honduras.R`.

## Cómo se identifican los atropellos

GBIF no tiene un campo para esto. Un registro es **confirmado** si pertenece a un proyecto de fauna atropellada de iNaturalist, o si la nota del observador dice que fue atropellado o que estaba muerto sobre la carretera. Queda **por revisar** si el animal estaba muerto junto a una vía, sin causa clara.

## Limitaciones

- Parte de los registros que vienen solo de iNaturalist no tiene la identificación confirmada (columna `calidad`: `needs_id` o `casual`).
- La columna `posible_duplicado` marca registros de la misma especie, día y zona, que pueden ser el mismo animal.
- El esfuerzo de observación es desigual entre años y lugares. El mapa muestra dónde se reportó, no dónde ocurre más.
- Nueve registros tienen la ubicación desplazada hasta unos 30 km por iNaturalist (columna `coordenadas_ocultas`).

## Fuentes y licencias

Datos consultados en GBIF.org el 23 de diciembre de 2026:

- iNaturalist contributors, iNaturalist (2026). iNaturalist Research-grade Observations. https://doi.org/10.15468/ab3s5x
- Pandelis G (2023). UTA Reptiles. University of Texas-Arlington. https://doi.org/10.15468/mlehrb
- Spencer C (2026). MVZ Herp Collection (Arctos). Museum of Vertebrate Zoology. https://doi.org/10.15468/pi1mts
- Mertz W, Ludt W, Clardy T, Robson S, Camacho N (2026). LACM Vertebrate Collection. Natural History Museum of Los Angeles County. https://doi.org/10.15468/77rmwd

Las observaciones que solo están en iNaturalist se consultaron con su API el mismo día.

Cada registro conserva su propia licencia en la columna `license`. Muchos son CC BY-NC, que no permite uso comercial. Los marcados como "todos los derechos reservados" incluyen solo datos básicos y el enlace a la observación, sin notas. El mapa muestra únicamente fotos con licencia Creative Commons, con su autoría.

Fondos del mapa: © OpenStreetMap contributors; imagen satelital de Esri y sus proveedores.
