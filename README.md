# SalvaBite

Plataforma para rescatar excedentes alimentarios de negocios locales de Manta. Su lema: **“La comida merece una segunda oportunidad.”**

## Funcionalidades MVP

- Registro, inicio y cierre de sesión con roles de cliente y negocio.
- Catálogo público con búsqueda, filtros y detalle de ofertas.
- Panel de negocio: establecimiento, publicación con foto en Supabase Storage, gestión de ofertas, reservas y confirmación de retiro.
- Panel de cliente: reserva con código de retiro y cancelación.
- Reservas atómicas en PostgreSQL: no permite exceder inventario ni duplicar reservas pendientes; las cancelaciones restauran disponibilidad.
- RLS, Storage policies y Realtime de ofertas.

## Ejecutar

```bash
npm install
npm run dev
```

Configura estas variables en `.env.local` y también en Vercel:

```env
VITE_SUPABASE_URL=https://tu-proyecto.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=sb_publishable_tu_clave_publica
```

Los scripts de base de datos están en `supabase/`. El proyecto Supabase conectado ya tiene aplicadas las migraciones.
