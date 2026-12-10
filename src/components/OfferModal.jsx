import { useState } from 'react'
import { supabase } from '../lib/supabase'

const money = (value) => `$${Number(value).toFixed(2)}`

export default function OfferModal({ offer, session, profile, onClose, onReserved, onLogin }) {
  const [quantity, setQuantity] = useState(1)
  const [loading, setLoading] = useState(false)
  const [message, setMessage] = useState('')
  const discount = Math.round((1 - offer.discounted_price / offer.original_price) * 100)
  const reserve = async () => {
    if (!session) return onLogin()
    if (profile?.role !== 'customer') return setMessage('Las reservas están disponibles para cuentas de cliente.')
    setLoading(true); setMessage('')
    const { data, error } = await supabase.rpc('create_reservation', { p_offer_id: offer.id, p_quantity: quantity })
    setLoading(false)
    if (error) return setMessage(error.message)
    setMessage(`¡Reserva confirmada! Tu código de retiro es ${data[0].pickup_code}.`)
    onReserved()
  }
  return <div className="fixed inset-0 z-50 grid place-items-center bg-[#183022]/50 p-4"><div className="max-h-[92vh] w-full max-w-xl overflow-y-auto rounded-3xl bg-[#FAFBF8] shadow-2xl"><div className="relative h-56 bg-[#e4eedc]"><img src={offer.image_url || 'https://images.unsplash.com/photo-1509440159596-0249088772ff?auto=format&fit=crop&w=900&q=85'} alt={offer.title} className="h-full w-full object-cover" /><button onClick={onClose} className="absolute right-4 top-4 rounded-full bg-white px-3 py-1.5 text-lg">×</button></div><div className="p-6"><p className="text-sm font-bold text-[#347449]">{offer.businesses?.name || 'Negocio local'}</p><div className="mt-1 flex items-start justify-between gap-3"><h2 className="text-3xl font-extrabold">{offer.title}</h2><span className="rounded-full bg-[#F4A261] px-2.5 py-1 text-xs font-extrabold">-{discount}%</span></div><p className="mt-3 text-[#52705a]">{offer.description || 'Excedente delicioso listo para ser rescatado.'}</p><div className="mt-5 grid grid-cols-2 gap-3 rounded-2xl bg-[#F0F5E9] p-4 text-sm"><p><b>Disponible</b><br />{offer.quantity_available} unidades</p><p><b>Retiro</b><br />{new Date(offer.pickup_start).toLocaleString('es-EC', { dateStyle: 'short', timeStyle: 'short' })}</p></div><div className="mt-5 flex items-end gap-2"><strong className="text-3xl">{money(offer.discounted_price)}</strong><span className="pb-1 text-sm text-[#7b917f] line-through">{money(offer.original_price)}</span></div>{message && <p className="mt-4 rounded-xl bg-[#e4eedc] p-3 text-sm font-semibold text-[#285b38]">{message}</p>}<div className="mt-6 flex gap-3"><select value={quantity} onChange={(e) => setQuantity(Number(e.target.value))} className="rounded-full border border-[#b9cfbb] bg-white px-4 font-bold">{Array.from({ length: Math.min(offer.quantity_available, 10) }, (_, i) => <option key={i + 1}>{i + 1}</option>)}</select><button disabled={loading || offer.quantity_available < 1} onClick={reserve} className="flex-1 rounded-full bg-[#347449] px-5 py-3 font-bold text-white disabled:opacity-60">{loading ? 'Reservando…' : session ? 'Reservar ahora' : 'Inicia sesión para reservar'}</button></div></div></div></div>
}
