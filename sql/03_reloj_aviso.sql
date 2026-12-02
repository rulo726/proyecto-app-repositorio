-- El reloj del agente programado (sesión 5), adaptado de curso/sesion-05/plantilla-agente/cron.sql.
-- Pegar en el SQL Editor de Supabase, UN BLOQUE CADA VEZ.
-- Antes: pg_cron y pg_net activadas, la función aviso-diario publicada sin verificación de JWT
-- y el AGENTE_TOKEN guardado en Vault con el nombre agente_token. Ningún token va escrito aquí.
--
-- Hora: 8:00 de Madrid = '0 7 * * *' en invierno (UTC+1). Desde el 28/03/2027 saldría a las 9:00.

-- 0. Comprobación (dos extensiones, un secreto de 43 caracteres)
select extname, extversion from pg_extension where extname in ('pg_cron', 'pg_net');
select length(decrypted_secret) as largo from vault.decrypted_secrets where name = 'agente_token';

-- 1. Prueba: la hora de "dentro de tres minutos", en UTC (copia cron_en_utc para el bloque 2)
select
  to_char(now() at time zone 'UTC' + interval '3 minutes', 'FMMI FMHH24') || ' * * *' as cron_en_utc,
  to_char(now() at time zone 'Europe/Madrid' + interval '3 minutes', 'HH24:MI') as sale_en_madrid;

-- 2. Programa el aviso. Cambia <cron> por lo del bloque 1 para probar; después, el bloque 4.
select cron.schedule(
  'aviso-diario',
  '<cron>',
  $$
  select net.http_post(
    url := 'https://acnmhdslkbobhzjsbisz.supabase.co/functions/v1/aviso-diario',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'agente_token')
    ),
    body := '{"segundo_plano": true}'::jsonb,
    timeout_milliseconds := 10000
  );
  $$
);

-- 3. ¿Qué ha pasado? (202 en net._http_response es lo bueno)
select jobid, jobname, schedule, active from cron.job order by jobid;
select j.jobname, d.status, d.return_message, d.start_time at time zone 'Europe/Madrid' as hora_madrid
from cron.job_run_details d join cron.job j using (jobid) order by d.start_time desc limit 10;
select id, status_code, left(content, 200) as respuesta, error_msg, created at time zone 'Europe/Madrid' as hora_madrid
from net._http_response order by created desc limit 5;

-- 4. Después de la prueba: todos los días a las 8:00 de Madrid
select cron.alter_job(
  job_id := (select jobid from cron.job where jobname = 'aviso-diario'),
  schedule := '0 7 * * *'
);

-- Pausar sin perderlo: active := false (y active := true para volver)
-- select cron.alter_job(job_id := (select jobid from cron.job where jobname = 'aviso-diario'), active := false);
