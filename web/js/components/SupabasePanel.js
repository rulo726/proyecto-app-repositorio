import React, { useState, useEffect, useCallback, useMemo } from 'react';
import htm from 'htm';
import {
  supabase,
  fetchVisitas,
  fetchFavoritosIds,
  addFavorito,
  removeFavorito,
} from '../services/supabaseClient.js';

const html = htm.bind(React.createElement);

export function SupabasePanel({ onAddClinic }) {
  const [user, setUser] = useState(null);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [authLoading, setAuthLoading] = useState(false);
  const [authMsg, setAuthMsg] = useState(null);

  const [visitas, setVisitas] = useState([]);
  const [loadingVisitas, setLoadingVisitas] = useState(true);
  const [visitasError, setVisitasError] = useState(null);

  const [favoritosIds, setFavoritosIds] = useState([]);
  const [onlyFavoritos, setOnlyFavoritos] = useState(false);

  const [filtroFecha, setFiltroFecha] = useState('');
  const [filtroTecnico, setFiltroTecnico] = useState('');
  const [filtroPrioridad, setFiltroPrioridad] = useState('');

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => {
      setUser(data?.session?.user ?? null);
    });
    const { data: listener } = supabase.auth.onAuthStateChange((_event, session) => {
      setUser(session?.user ?? null);
    });
    return () => listener?.subscription?.unsubscribe();
  }, []);

  const loadVisitas = useCallback(async () => {
    setLoadingVisitas(true);
    setVisitasError(null);
    try {
      const rows = await fetchVisitas({
        fecha: filtroFecha,
        tecnico: filtroTecnico,
        prioridad: filtroPrioridad,
      });
      setVisitas(rows);
    } catch (err) {
      setVisitasError(err.message || 'Error al cargar visitas desde Supabase');
    } finally {
      setLoadingVisitas(false);
    }
  }, [filtroFecha, filtroTecnico, filtroPrioridad]);

  useEffect(() => {
    loadVisitas();
  }, [loadVisitas]);

  const loadFavoritos = useCallback(async () => {
    if (!user) {
      setFavoritosIds([]);
      setOnlyFavoritos(false);
      return;
    }
    try {
      const ids = await fetchFavoritosIds(user.id);
      setFavoritosIds(ids);
    } catch (err) {
      setAuthMsg({ type: 'error', text: err.message });
    }
  }, [user]);

  useEffect(() => {
    loadFavoritos();
  }, [loadFavoritos]);

  const handleSignIn = async (e) => {
    e.preventDefault();
    setAuthLoading(true);
    setAuthMsg(null);
    const { error } = await supabase.auth.signInWithPassword({ email, password });
    setAuthLoading(false);
    if (error) {
      setAuthMsg({ type: 'error', text: error.message });
    } else {
      setAuthMsg({ type: 'ok', text: 'Sesión iniciada.' });
      setPassword('');
    }
  };

  const handleSignUp = async () => {
    setAuthLoading(true);
    setAuthMsg(null);
    const { error } = await supabase.auth.signUp({ email, password });
    setAuthLoading(false);
    if (error) {
      setAuthMsg({ type: 'error', text: error.message });
    } else {
      setAuthMsg({ type: 'ok', text: 'Cuenta creada. Ya puedes usar tus favoritos.' });
      setPassword('');
    }
  };

  const handleSignOut = async () => {
    await supabase.auth.signOut();
    setAuthMsg(null);
  };

  const handleToggleFavorito = async (visitaId) => {
    if (!user) return;
    const isFav = favoritosIds.includes(visitaId);
    try {
      if (isFav) {
        await removeFavorito(user.id, visitaId);
        setFavoritosIds((prev) => prev.filter((id) => id !== visitaId));
      } else {
        await addFavorito(visitaId);
        setFavoritosIds((prev) => [...prev, visitaId]);
      }
    } catch (err) {
      setAuthMsg({ type: 'error', text: err.message });
    }
  };

  const handleSendToPlanner = (v) => {
    if (!onAddClinic) return;
    onAddClinic({
      name: v.clinica,
      address: v.direccion,
      lat: Number(v.latitud),
      lng: Number(v.longitud),
      durationMin: Number(v.duracion_min) || 45,
      priority: String(v.prioridad || '').toLowerCase() === 'urgente' ? 'urgent' : 'normal',
    });
  };

  const visibleVisitas = useMemo(() => {
    if (!onlyFavoritos) return visitas;
    const favSet = new Set(favoritosIds);
    return visitas.filter((v) => favSet.has(v.id));
  }, [visitas, onlyFavoritos, favoritosIds]);

  return html`
    <section class="bg-white rounded-2xl border border-slate-200 shadow-sm p-4 lg:p-5 space-y-4">
      <div class="flex flex-wrap items-center justify-between gap-3 border-b border-slate-100 pb-3">
        <div>
          <h2 class="text-base font-bold text-slate-900">
            Histórico de Visitas (Supabase)
          </h2>
          <p class="text-xs text-slate-500">
            Consulta hasta 50 visitas reales simuladas, filtra por fecha/técnico/prioridad y guarda tus favoritas.
          </p>
        </div>

        ${user
          ? html`
              <div class="flex items-center gap-2 bg-emerald-50 border border-emerald-200 rounded-lg px-3 py-1.5">
                <span class="text-xs font-medium text-emerald-800">${user.email}</span>
                <button
                  type="button"
                  onClick=${handleSignOut}
                  class="text-xs font-semibold text-rose-700 hover:underline"
                >
                  Salir
                </button>
              </div>
            `
          : html`
              <form onSubmit=${handleSignIn} class="flex flex-wrap items-center gap-2">
                <input
                  type="email"
                  required
                  value=${email}
                  onInput=${(e) => setEmail(e.target.value)}
                  placeholder="Email"
                  class="px-2.5 py-1.5 text-xs border border-slate-300 rounded-lg"
                />
                <input
                  type="password"
                  required
                  value=${password}
                  onInput=${(e) => setPassword(e.target.value)}
                  placeholder="Contraseña"
                  class="px-2.5 py-1.5 text-xs border border-slate-300 rounded-lg"
                />
                <button
                  type="submit"
                  disabled=${authLoading}
                  class="px-3 py-1.5 text-xs font-semibold text-white bg-blue-600 hover:bg-blue-700 rounded-lg"
                >
                  Entrar
                </button>
                <button
                  type="button"
                  disabled=${authLoading}
                  onClick=${handleSignUp}
                  class="px-3 py-1.5 text-xs font-semibold text-slate-700 bg-slate-100 hover:bg-slate-200 rounded-lg border border-slate-200"
                >
                  Registrarse
                </button>
              </form>
            `}
      </div>

      ${authMsg && html`
        <div
          class=${`text-xs px-3 py-2 rounded-lg border ${
            authMsg.type === 'error'
              ? 'bg-rose-50 text-rose-700 border-rose-200'
              : 'bg-emerald-50 text-emerald-700 border-emerald-200'
          }`}
        >
          ${authMsg.text}
        </div>
      `}

      <!-- Filtros -->
      <div class="flex flex-wrap items-center gap-2">
        <input
          type="date"
          value=${filtroFecha}
          onChange=${(e) => setFiltroFecha(e.target.value)}
          class="px-2.5 py-1.5 text-xs border border-slate-300 rounded-lg"
          title="Filtrar por fecha"
        />
        <select
          value=${filtroTecnico}
          onChange=${(e) => setFiltroTecnico(e.target.value)}
          class="px-2.5 py-1.5 text-xs border border-slate-300 rounded-lg bg-white"
        >
          <option value="">Todos los técnicos</option>
          <option value="Ana Fernández">Ana Fernández</option>
          <option value="Carlos Ruiz">Carlos Ruiz</option>
          <option value="Javier García">Javier García</option>
          <option value="Marta López">Marta López</option>
        </select>
        <select
          value=${filtroPrioridad}
          onChange=${(e) => setFiltroPrioridad(e.target.value)}
          class="px-2.5 py-1.5 text-xs border border-slate-300 rounded-lg bg-white"
        >
          <option value="">Todas las prioridades</option>
          <option value="Urgente">Urgente</option>
          <option value="Normal">Normal</option>
        </select>

        ${user && html`
          <label class="inline-flex items-center gap-1.5 text-xs font-medium text-slate-700 ml-auto cursor-pointer">
            <input
              type="checkbox"
              checked=${onlyFavoritos}
              onChange=${(e) => setOnlyFavoritos(e.target.checked)}
              class="rounded border-slate-300"
            />
            Solo mis favoritos (${favoritosIds.length})
          </label>
        `}
      </div>

      ${visitasError && html`
        <div class="text-xs text-rose-700 bg-rose-50 border border-rose-200 rounded-lg p-3">
          ${visitasError}
        </div>
      `}

      <!-- Tabla -->
      <div class="overflow-x-auto max-h-72 overflow-y-auto border border-slate-200 rounded-xl">
        <table class="w-full text-left text-xs">
          <thead class="bg-slate-50 text-slate-600 sticky top-0 border-b border-slate-200">
            <tr>
              <th class="px-3 py-2 font-semibold">Fecha</th>
              <th class="px-3 py-2 font-semibold">Clínica</th>
              <th class="px-3 py-2 font-semibold">Técnico</th>
              <th class="px-3 py-2 font-semibold">Prioridad</th>
              <th class="px-3 py-2 font-semibold">Est. / Real</th>
              <th class="px-3 py-2 font-semibold text-right">Acciones</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-slate-100">
            ${loadingVisitas
              ? html`<tr><td colspan="6" class="px-3 py-4 text-center text-slate-500">Cargando visitas...</td></tr>`
              : visibleVisitas.length === 0
              ? html`<tr><td colspan="6" class="px-3 py-4 text-center text-slate-500">Sin resultados para estos filtros.</td></tr>`
              : visibleVisitas.map((v) => {
                  const isFav = favoritosIds.includes(v.id);
                  return html`
                    <tr key=${v.id} class="hover:bg-slate-50">
                      <td class="px-3 py-2 whitespace-nowrap text-slate-600">${v.fecha}</td>
                      <td class="px-3 py-2">
                        <div class="font-semibold text-slate-900">${v.clinica}</div>
                        <div class="text-[11px] text-slate-500">${v.direccion}</div>
                      </td>
                      <td class="px-3 py-2 whitespace-nowrap">${v.tecnico}</td>
                      <td class="px-3 py-2 whitespace-nowrap">
                        <span
                          class=${`px-2 py-0.5 rounded-full text-[11px] font-semibold ${
                            v.prioridad === 'Urgente'
                              ? 'bg-rose-50 text-rose-700 border border-rose-200'
                              : 'bg-slate-100 text-slate-700'
                          }`}
                        >
                          ${v.prioridad}
                        </span>
                      </td>
                      <td class="px-3 py-2 whitespace-nowrap text-slate-700">
                        ${v.tiempo_traslado_estimado_min} / <strong>${v.tiempo_traslado_real_min} min</strong>
                      </td>
                      <td class="px-3 py-2 whitespace-nowrap text-right space-x-1">
                        ${user && html`
                          <button
                            type="button"
                            onClick=${() => handleToggleFavorito(v.id)}
                            class=${`px-2 py-1 rounded border text-xs ${
                              isFav
                                ? 'bg-amber-50 border-amber-300 text-amber-700'
                                : 'bg-white border-slate-200 text-slate-500 hover:text-amber-600'
                            }`}
                            title=${isFav ? 'Quitar de favoritos' : 'Guardar en favoritos'}
                          >
                            ${isFav ? '★' : '☆'}
                          </button>
                        `}
                        <button
                          type="button"
                          onClick=${() => handleSendToPlanner(v)}
                          class="px-2 py-1 rounded bg-blue-50 hover:bg-blue-100 text-blue-700 font-semibold border border-blue-200"
                          title="Añadir esta clínica al planificador"
                        >
                          + Ruta
                        </button>
                      </td>
                    </tr>
                  `;
                })}
          </tbody>
        </table>
      </div>

      <footer class="text-[11px] text-slate-400 pt-1 flex flex-wrap justify-between gap-2">
        <span>Fuente: datos simulados de movilidad en auto en España (152 visitas).</span>
        <span>Licencia: pendiente de definir · Proyecto DentalRoute VRP</span>
      </footer>
    </section>
  `;
}
