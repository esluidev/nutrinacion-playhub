-- 0024: los enfoques de salud se llaman etiquetas (Luis, 2026-11-29), también en la tabla de storyboards.
--
-- Las etiquetas siguen siendo una lista cerrada (decisión 007: un código nuevo pide una migración). Suman los códigos
-- del huevo, NUTRICION y AVES, y la subcategoría suma GENERAL. Un valor nuevo de un enum no se puede usar en la misma
-- transacción en que se crea: las reglas por categoría que lo usan van en 0025.

alter type enfoque_salud rename to etiqueta_storyboard;
alter type etiqueta_storyboard add value 'NUTRICION';
alter type etiqueta_storyboard add value 'AVES';
alter type subcategoria_storyboard add value 'GENERAL';

alter table storyboards rename column enfoques_salud to etiquetas;
alter index storyboards_enfoques_salud_idx rename to storyboards_etiquetas_idx;
