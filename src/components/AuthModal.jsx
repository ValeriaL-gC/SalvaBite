import { useState } from 'react'
import { supabase } from '../lib/supabase'

export default function AuthModal({ initialRole = 'customer', onClose }) {
  const [mode, setMode] = useState('login')
  const [role, setRole] = useState(initialRole)
  const [form, setForm] = useState({ fullName: '', email: '', password: '' })
  const [message, setMessage] = useState('')
  const [loading, setLoading] = useState(false)

  const updateField = (event) => setForm({ ...form, [event.target.name]: event.target.value })

  const submit = async (event) => {
    event.preventDefault()
    if (!supabase) return setMessage('Agrega las variables de Supabase en .env.local para continuar.')
    setLoading(true)
    setMessage('')
    const result = mode === 'login'
      ? await supabase.auth.signInWithPassword({ email: form.email, password: form.password })
      : await supabase.auth.signUp({ email: form.email, password: form.password, options: { data: { full_name: form.fullName, role } } })
    setLoading(false)
    if (result.error) return setMessage(result.error.message)
    if (mode === 'signup' && !result.data.session) return setMessage('Revisa tu correo para confirmar la cuenta y luego inicia sesión.')
    onClose()
  }

  return <div className="fixed inset-0 z-50 grid place-items-center bg-[#183022]/45 p-4" role="dialog" aria-modal="true" aria-labelledby="auth-title">
    <div className="w-full max-w-md rounded-3xl bg-[#FAFBF8] p-6 shadow-2xl sm:p-8"><div className="flex items-start justify-between"><div><p className="text-sm font-bold uppercase tracking-[0.14em] text-[#347449]">SalvaBite</p><h2 id="auth-title" className="mt-1 text-3xl font-extrabold">{mode === 'login' ? 'Bienvenido de nuevo' : 'Crea tu cuenta'}</h2></div><button type="button" onClick={onClose} className="rounded-full p-2 text-xl text-[#52705a]" aria-label="Cerrar">×</button></div>
      <form onSubmit={submit} className="mt-6 space-y-4">{mode === 'signup' && <><label className="block text-sm font-bold">Nombre completo<input required name="fullName" value={form.fullName} onChange={updateField} className="mt-1.5 w-full rounded-xl border border-[#cbdcca] bg-white px-4 py-3 outline-none focus:border-[#347449]" /></label><div><p className="text-sm font-bold">Quiero usar SalvaBite como</p><div className="mt-2 grid grid-cols-2 gap-2"><button type="button" onClick={() => setRole('customer')} className={`rounded-xl border px-3 py-2.5 text-sm font-bold ${role === 'customer' ? 'border-[#347449] bg-[#e4eedc] text-[#347449]' : 'border-[#cbdcca] bg-white'}`}>Cliente</button><button type="button" onClick={() => setRole('business')} className={`rounded-xl border px-3 py-2.5 text-sm font-bold ${role === 'business' ? 'border-[#347449] bg-[#e4eedc] text-[#347449]' : 'border-[#cbdcca] bg-white'}`}>Negocio</button></div></div></>}<label className="block text-sm font-bold">Correo electrónico<input required type="email" name="email" value={form.email} onChange={updateField} className="mt-1.5 w-full rounded-xl border border-[#cbdcca] bg-white px-4 py-3 outline-none focus:border-[#347449]" /></label><label className="block text-sm font-bold">Contraseña<input required minLength="6" type="password" name="password" value={form.password} onChange={updateField} className="mt-1.5 w-full rounded-xl border border-[#cbdcca] bg-white px-4 py-3 outline-none focus:border-[#347449]" /></label>{message && <p className="rounded-xl bg-[#fff0e4] px-3 py-2 text-sm text-[#8a4a17]">{message}</p>}<button disabled={loading} className="w-full rounded-full bg-[#347449] px-5 py-3.5 font-bold text-white disabled:opacity-60">{loading ? 'Procesando…' : mode === 'login' ? 'Iniciar sesión' : 'Crear cuenta'}</button></form>
      <p className="mt-5 text-center text-sm text-[#52705a]">{mode === 'login' ? '¿Aún no tienes cuenta?' : '¿Ya tienes cuenta?'} <button onClick={() => { setMode(mode === 'login' ? 'signup' : 'login'); setMessage('') }} className="font-bold text-[#347449]">{mode === 'login' ? 'Regístrate' : 'Inicia sesión'}</button></p>
    </div>
  </div>
}
