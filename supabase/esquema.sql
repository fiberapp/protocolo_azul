-- Círculo Azul · Protocolo Azul — esquema del servidor (Supabase / PostgreSQL)
-- Se puede ejecutar varias veces. Principio: el público nunca lee tablas con datos personales.

create table if not exists public.alertas (
  id bigint generated always as identity primary key, uid text unique not null, token_hash text not null,
  creado timestamptz not null default now(), persona text, ficha text, inicio timestamptz not null default now(),
  cierre timestamptz, encontrado boolean, activa boolean not null default true, lat double precision, lon double precision);
create table if not exists public.guardianes (
  id bigint generated always as identity primary key, creado timestamptz default now(), user_id uuid unique,
  nombre text, tipo text, zona text, estado text not null default 'pendiente', documentos text);
create table if not exists public.pedidos (
  id bigint generated always as identity primary key, uid text unique, creado timestamptz default now(), items text[], detalle jsonb,
  total numeric, fondo numeric, fecha timestamptz, nombre text, telefono text, ciudad text, estado text not null default 'enviado');
create table if not exists public.salidas (
  id bigint generated always as identity primary key, creado timestamptz default now(), persona text, motivo text,
  acompanante text, desde timestamptz, hasta timestamptz);
create table if not exists public.eventos (
  id bigint generated always as identity primary key, creado timestamptz default now(), alerta text, tipo text, detalle text,
  lat double precision, lon double precision);
create table if not exists public.productos (
  id bigint generated always as identity primary key, codigo text unique not null, nombre text not null, descripcion text,
  precio numeric not null, desde boolean default false, mensual boolean default false, todo_al_fondo boolean default false,
  referencia text, muestra text, entrega text, disponibilidad text default 'pedido', categoria text, requisito text,
  imagen text, alibaba text, alibaba_url text, orden int default 100, activo boolean default true, actualizado timestamptz default now());
create table if not exists public.visitas (id uuid primary key, creado timestamptz default now());
-- Quién coordina. Tener una cuenta NO basta: hay que estar en esta lista.
create table if not exists public.coordinadores (user_id uuid primary key, nombre text);

do $$ declare t text; p record; begin
  foreach t in array array['alertas','guardianes','pedidos','salidas','eventos','productos','visitas','coordinadores'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    for p in select policyname from pg_policies where schemaname='public' and tablename=t loop
      execute format('drop policy %I on public.%I', p.policyname, t); end loop;
  end loop; end $$;

create or replace function public.es_coordinacion() returns boolean language sql stable security definer set search_path='' as
$$ select exists (select 1 from public.coordinadores c where c.user_id = auth.uid()) $$;
create or replace function public.es_guardian() returns boolean language sql stable security definer set search_path='' as
$$ select exists (select 1 from public.guardianes g where g.user_id = auth.uid() and g.estado = 'aprobado') $$;

-- Coordinación: lee y actualiza
do $$ declare t text; begin
  foreach t in array array['guardianes','pedidos','salidas','eventos'] loop
    execute format('create policy coord_lee on public.%I for select to authenticated using (public.es_coordinacion())', t);
    execute format('create policy coord_actualiza on public.%I for update to authenticated using (public.es_coordinacion()) with check (public.es_coordinacion())', t);
    execute format('grant select, update on public.%I to authenticated', t);
  end loop; end $$;
create policy coord_lee on public.alertas for select to authenticated using (public.es_coordinacion());
create policy coord_actualiza on public.alertas for update to authenticated using (public.es_coordinacion()) with check (public.es_coordinacion());
grant select (id,uid,creado,persona,ficha,inicio,cierre,encontrado,activa,lat,lon), update (cierre,encontrado,activa) on public.alertas to authenticated;

-- Público: solo envía formularios, con estado inicial fijo y textos acotados
create policy envia on public.guardianes for insert to anon, authenticated with check (estado='pendiente' and user_id is null and length(nombre)<=120 and coalesce(length(zona),0)<=200 and coalesce(length(documentos),0)<=200);
create policy envia on public.pedidos for insert to anon, authenticated with check (estado='enviado' and coalesce(length(nombre),0)<=120 and coalesce(length(telefono),0)<=30);
create policy envia on public.salidas for insert to anon, authenticated with check (coalesce(length(motivo),0)<=200);
create policy envia on public.eventos for insert to anon, authenticated with check (tipo in ('activacion','cierre','replica','avistamiento') and coalesce(length(detalle),0)<=500);
grant insert (nombre,tipo,zona,estado,documentos) on public.guardianes to anon, authenticated;
grant insert (uid,items,detalle,total,fondo,fecha,nombre,telefono,ciudad,estado) on public.pedidos to anon, authenticated;
grant insert (persona,motivo,acompanante,desde,hasta) on public.salidas to anon, authenticated;
grant insert (alerta,tipo,detalle,lat,lon) on public.eventos to anon, authenticated;

create policy ver_catalogo on public.productos for select to anon, authenticated using (activo);
create policy coord_edita on public.productos for all to authenticated using (public.es_coordinacion()) with check (public.es_coordinacion());
grant select on public.productos to anon, authenticated; grant insert, update, delete on public.productos to authenticated;

-- Activar: guarda solo la huella del testigo secreto de la familia
create or replace function public.activar_alerta(p_uid text, p_token text, p_persona text, p_ficha text, p_lat double precision default null, p_lon double precision default null)
returns void language plpgsql security definer set search_path='' as $$ begin
  if p_uid !~ '^[0-9a-f]{16}$' or p_token !~ '^[0-9a-f]{48}$' then raise exception 'datos no válidos'; end if;
  insert into public.alertas(uid,token_hash,persona,ficha,lat,lon,inicio,activa)
  values (p_uid, encode(sha256(convert_to(p_token,'UTF8')),'hex'), left(p_persona,120), left(p_ficha,2000), p_lat, p_lon, now(), true)
  on conflict (uid) do nothing; end $$;
-- Cerrar: solo quien tiene el testigo
create or replace function public.cerrar_alerta(p_uid text, p_token text) returns boolean language plpgsql security definer set search_path='' as $$ begin
  update public.alertas set activa=false, encontrado=true, cierre=now()
  where uid=p_uid and activa and token_hash=encode(sha256(convert_to(p_token,'UTF8')),'hex');
  return found; end $$;
-- Alertas a menos de 5 km. Público: sin nombre ni ficha y con posición aproximada (~1 km).
-- Guardianes aprobados y coordinación: datos completos.
create or replace function public.alertas_cerca(p_lat double precision, p_lon double precision)
returns table(uid text, persona text, inicio timestamptz, lat double precision, lon double precision, ficha text)
language sql stable security definer set search_path='' as $$
  with v as (select public.es_coordinacion() or public.es_guardian() as ok)
  select a.uid, case when v.ok then a.persona else 'Persona con autismo' end, a.inicio,
         case when v.ok then a.lat else round(a.lat::numeric,2)::double precision end,
         case when v.ok then a.lon else round(a.lon::numeric,2)::double precision end,
         case when v.ok then a.ficha end
  from public.alertas a, v
  where a.activa and a.inicio > now() - interval '30 days' and a.lat is not null
    and 12742 * asin(least(1, sqrt(power(sin(radians(a.lat-p_lat)/2),2) + cos(radians(p_lat))*cos(radians(a.lat))*power(sin(radians(a.lon-p_lon)/2),2)))) <= 5
  order by a.inicio desc limit 20 $$;
create or replace function public.estado_pedidos(p_uids text[]) returns table(uid text, estado text) language sql stable security definer set search_path='' as
$$ select p.uid, p.estado from public.pedidos p where p.uid = any(p_uids[1:50]) $$;
create or replace function public.registrar_visita(p_id uuid) returns bigint language plpgsql security definer set search_path='' as $$ begin
  insert into public.visitas(id) values (p_id) on conflict do nothing; return (select count(*) from public.visitas); end $$;

revoke all on function public.activar_alerta(text,text,text,text,double precision,double precision), public.cerrar_alerta(text,text), public.alertas_cerca(double precision,double precision), public.estado_pedidos(text[]), public.registrar_visita(uuid), public.es_coordinacion(), public.es_guardian() from public;
grant execute on function public.activar_alerta(text,text,text,text,double precision,double precision), public.cerrar_alerta(text,text), public.alertas_cerca(double precision,double precision), public.estado_pedidos(text[]), public.registrar_visita(uuid) to anon, authenticated;
grant execute on function public.es_coordinacion(), public.es_guardian() to authenticated;

-- Después: crea el usuario en Authentication > Users y agrégalo aquí
-- insert into public.coordinadores(user_id,nombre) values ('UUID-DEL-USUARIO','Nombre');
