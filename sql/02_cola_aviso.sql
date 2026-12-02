-- Cola del agente programado (sesión 5): "las visitas de hoy".
-- Mis datos son históricos (15 días, del 02/11/2026 al 20/11/2026), así que cada día de los
-- datos se "publica" un día real a las 7:00 de Madrid, empezando HOY (el día que se ejecuta).
-- Ejecutado el 02/12: un día de visitas por día hasta el 16/12, así que llega al 09/12.
-- Es una demostración: el modelo vio el 80 % de estas filas al entrenar (fuga de datos).
--
-- Pegar en el SQL Editor de Supabase, un bloque cada vez, y pulsar Run.

-- 1. La columna de llegada
alter table public.visitas_tecnicas add column if not exists publicado_en timestamptz;

-- 2. La cola: el día n de los datos se publica el día n (contando desde hoy) a las 7:00 de Madrid
with cola as (
  select id, dense_rank() over (order by fecha) - 1 as dia
  from public.visitas_tecnicas
)
update public.visitas_tecnicas t
set publicado_en = ((current_date + time '07:00') at time zone 'Europe/Madrid') + cola.dia * interval '1 day'
from cola
where t.id = cola.id;

-- 3. La vista que lee el agente: solo lo ya publicado (respeta la RLS de la tabla)
create or replace view public.visitas_tecnicas_publicadas with (security_invoker = true) as
  select * from public.visitas_tecnicas where publicado_en <= now();
grant select on public.visitas_tecnicas_publicadas to anon, authenticated;

-- 4. Comprobación: cuántas visitas salen cada día (unas 10) y cuántas hay ya publicadas
select (publicado_en at time zone 'Europe/Madrid')::date as dia_madrid, count(*) as visitas
from public.visitas_tecnicas group by 1 order by 1;
select count(*) as publicadas_ya from public.visitas_tecnicas_publicadas;
