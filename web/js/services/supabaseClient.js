import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm';

export const SUPABASE_URL = 'https://acnmhdslkbobhzjsbisz.supabase.co';
// Clave publicable (protegida por RLS en Supabase; nunca usar service_role/sb_secret aquí).
export const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_4TOUTkIsjJr8ICW04gGkKA_oacJleok';

export const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY);

export async function fetchVisitas({ fecha = '', tecnico = '', prioridad = '' } = {}) {
  let query = supabase
    .from('visitas_tecnicas')
    .select(
      'id, fecha, clinica, direccion, latitud, longitud, tecnico, tipo_reparacion, duracion_min, prioridad, tiempo_traslado_estimado_min, tiempo_traslado_real_min'
    )
    .order('fecha', { ascending: false })
    .limit(50);

  if (fecha) query = query.eq('fecha', fecha);
  if (tecnico) query = query.eq('tecnico', tecnico);
  if (prioridad) query = query.eq('prioridad', prioridad);

  const { data, error } = await query;
  if (error) throw error;
  return data || [];
}

export async function fetchFavoritosIds(userId) {
  if (!userId) return [];
  const { data, error } = await supabase
    .from('favoritos_visitas')
    .select('visita_id')
    .eq('user_id', userId);
  if (error) throw error;
  return (data || []).map((row) => row.visita_id);
}

export async function addFavorito(visitaId) {
  const { error } = await supabase
    .from('favoritos_visitas')
    .insert({ visita_id: visitaId });
  if (error) throw error;
}

export async function removeFavorito(userId, visitaId) {
  const { error } = await supabase
    .from('favoritos_visitas')
    .delete()
    .eq('user_id', userId)
    .eq('visita_id', visitaId);
  if (error) throw error;
}
