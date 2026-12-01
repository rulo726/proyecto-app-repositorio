import React, { useState, useEffect } from 'react';
import htm from 'htm';

const html = htm.bind(React.createElement);

const API_URL = 'https://proyecto-app-repositorio.onrender.com';

const TECNICOS = ['Ana Fernández', 'Carlos Ruiz', 'Javier García', 'Marta López'];
const TIPOS_REPARACION = [
  'Mantenimiento sillón',
  'Cambio turbina',
  'Calibración rayos X',
  'Revisión autoclave',
  'Reparación compresor',
];

export function PredictionPanel() {
  const [fecha, setFecha] = useState('2026-11-02');
  const [latitud, setLatitud] = useState(40.435362);
  const [longitud, setLongitud] = useState(-3.703873);
  const [tecnico, setTecnico] = useState('Carlos Ruiz');
  const [tipoReparacion, setTipoReparacion] = useState('Mantenimiento sillón');
  const [duracionMin, setDuracionMin] = useState(42);
  const [prioridad, setPrioridad] = useState('Normal');
  const [estimadoMin, setEstimadoMin] = useState(16);

  const [maeMin, setMaeMin] = useState(4.02);
  const [loading, setLoading] = useState(false);
  const [resultado, setResultado] = useState(null);
  const [error, setError] = useState(null);

  useEffect(() => {
    fetch(`${API_URL}/info`)
      .then((res) => (res.ok ? res.json() : null))
      .then((data) => {
        if (data && typeof data.mae_modelo_minutos === 'number') {
          setMaeMin(data.mae_modelo_minutos);
        }
      })
      .catch(() => {
        // Si el plan gratis está dormido al cargar, mantenemos el MAE conocido de metricas.json
      });
  }, []);

  const handlePredict = async (e) => {
    e.preventDefault();
    setLoading(true);
    setError(null);
    setResultado(null);

    try {
      const response = await fetch(`${API_URL}/predict`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          fecha,
          latitud: Number(latitud),
          longitud: Number(longitud),
          tecnico,
          tipo_reparacion: tipoReparacion,
          duracion_min: Number(duracionMin),
          prioridad,
          tiempo_traslado_estimado_min: Number(estimadoMin),
        }),
      });

      if (!response.ok) {
        const detail = await response.text();
        throw new Error(`Error ${response.status} al consultar el modelo: ${detail}`);
      }

      const data = await response.json();
      setResultado(data.tiempo_traslado_real_min);
    } catch (err) {
      setError(
        err.message ||
          'No se pudo conectar con la API del modelo. Comprueba si Render está despierto.'
      );
    } finally {
      setLoading(false);
    }
  };

  return html`
    <section class="bg-white rounded-2xl border border-slate-200 shadow-sm p-4 lg:p-5 space-y-4">
      <div class="border-b border-slate-100 pb-3 flex flex-wrap items-center justify-between gap-2">
        <div>
          <h2 class="text-base font-bold text-slate-900">
            Predicción de Tiempo de Traslado (API Render)
          </h2>
          <p class="text-xs text-slate-500">
            Estima el tiempo real en coche usando el modelo RandomForestRegressor (error medio ±${maeMin} min).
          </p>
        </div>
        <span class="text-[11px] font-medium px-2.5 py-1 rounded-full bg-blue-50 text-blue-700 border border-blue-200">
          MAE: ${maeMin} min
        </span>
      </div>

      <form onSubmit=${handlePredict} class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3 text-xs">
        <label class="space-y-1">
          <span class="font-semibold text-slate-700 block">Fecha</span>
          <input
            type="date"
            required
            value=${fecha}
            onChange=${(e) => setFecha(e.target.value)}
            class="w-full px-2.5 py-1.5 border border-slate-300 rounded-lg"
          />
        </label>

        <label class="space-y-1">
          <span class="font-semibold text-slate-700 block">Técnico</span>
          <select
            value=${tecnico}
            onChange=${(e) => setTecnico(e.target.value)}
            class="w-full px-2.5 py-1.5 border border-slate-300 rounded-lg bg-white"
          >
            ${TECNICOS.map((t) => html`<option key=${t} value=${t}>${t}</option>`)}
          </select>
        </label>

        <label class="space-y-1">
          <span class="font-semibold text-slate-700 block">Tipo de intervención</span>
          <select
            value=${tipoReparacion}
            onChange=${(e) => setTipoReparacion(e.target.value)}
            class="w-full px-2.5 py-1.5 border border-slate-300 rounded-lg bg-white"
          >
            ${TIPOS_REPARACION.map((tr) => html`<option key=${tr} value=${tr}>${tr}</option>`)}
          </select>
        </label>

        <label class="space-y-1">
          <span class="font-semibold text-slate-700 block">Prioridad</span>
          <select
            value=${prioridad}
            onChange=${(e) => setPrioridad(e.target.value)}
            class="w-full px-2.5 py-1.5 border border-slate-300 rounded-lg bg-white"
          >
            <option value="Normal">Normal</option>
            <option value="Urgente">Urgente</option>
          </select>
        </label>

        <label class="space-y-1">
          <span class="font-semibold text-slate-700 block">Latitud</span>
          <input
            type="number"
            step="0.000001"
            required
            value=${latitud}
            onInput=${(e) => setLatitud(e.target.value)}
            class="w-full px-2.5 py-1.5 border border-slate-300 rounded-lg"
          />
        </label>

        <label class="space-y-1">
          <span class="font-semibold text-slate-700 block">Longitud</span>
          <input
            type="number"
            step="0.000001"
            required
            value=${longitud}
            onInput=${(e) => setLongitud(e.target.value)}
            class="w-full px-2.5 py-1.5 border border-slate-300 rounded-lg"
          />
        </label>

        <label class="space-y-1">
          <span class="font-semibold text-slate-700 block">Duración trabajo (min)</span>
          <input
            type="number"
            min="0"
            required
            value=${duracionMin}
            onInput=${(e) => setDuracionMin(e.target.value)}
            class="w-full px-2.5 py-1.5 border border-slate-300 rounded-lg"
          />
        </label>

        <label class="space-y-1">
          <span class="font-semibold text-slate-700 block">Traslado estimado (min)</span>
          <input
            type="number"
            min="0"
            step="0.1"
            required
            value=${estimadoMin}
            onInput=${(e) => setEstimadoMin(e.target.value)}
            class="w-full px-2.5 py-1.5 border border-slate-300 rounded-lg"
          />
        </label>

        <div class="sm:col-span-2 lg:col-span-4 flex flex-wrap items-center gap-3 pt-1">
          <button
            type="submit"
            disabled=${loading}
            class="px-4 py-2 text-xs font-semibold text-white bg-blue-600 hover:bg-blue-700 disabled:bg-slate-400 rounded-lg shadow-sm transition"
          >
            ${loading ? 'Consultando modelo...' : 'Predecir traslado real'}
          </button>

          ${loading && html`
            <span class="text-xs text-amber-700 font-medium">
              Despertando el modelo, puede tardar un minuto...
            </span>
          `}

          ${resultado !== null && html`
            <div class="text-xs bg-emerald-50 text-emerald-800 border border-emerald-200 rounded-lg px-3 py-2 font-semibold">
              Traslado real predicho: <span class="text-sm font-bold">${resultado} minutos</span> (error medio del modelo: ±${maeMin} min)
            </div>
          `}

          ${error && html`
            <div class="text-xs bg-rose-50 text-rose-700 border border-rose-200 rounded-lg px-3 py-2">
              ${error}
            </div>
          `}
        </div>
      </form>
    </section>
  `;
}
