-- Pollos Rellenos Dolly · tablas y funciones
-- Todo lo de esta app empieza por "pollo_": no toca nada de las otras tablas del proyecto.
-- Nadie puede leer ni escribir las tablas directamente: solo por las funciones, y solo con la clave del negocio.

create table if not exists public.pollo_docs (
  col text not null check (col in ('pedidos','gastos')),
  id text not null check (char_length(id) between 1 and 64),
  datos jsonb not null default '{}'::jsonb,
  actualizado timestamptz not null default now(),
  primary key (col, id)
);
create table if not exists public.pollo_config (k text primary key, v text not null);

alter table public.pollo_docs enable row level security;
alter table public.pollo_config enable row level security;
revoke all on public.pollo_docs from anon, authenticated;
revoke all on public.pollo_config from anon, authenticated;

create or replace function public.pollo_ok(p_clave text) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if p_clave is null or not exists (
    select 1 from public.pollo_config
     where k = 'clave' and v = encode(sha256(convert_to('dolly:' || p_clave, 'UTF8')), 'hex')
  ) then
    perform pg_sleep(1);
    raise exception 'clave incorrecta';
  end if;
end $$;

create or replace function public.pollo_leer(p_clave text) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.pollo_ok(p_clave);
  return jsonb_build_object(
    'pedidos', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'datos', datos) order by id) from public.pollo_docs where col = 'pedidos'), '[]'::jsonb),
    'gastos',  coalesce((select jsonb_agg(jsonb_build_object('id', id, 'datos', datos) order by id) from public.pollo_docs where col = 'gastos'),  '[]'::jsonb)
  );
end $$;

create or replace function public.pollo_guardar(p_clave text, p_col text, p_id text, p_datos jsonb, p_mezclar boolean default false) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.pollo_ok(p_clave);
  if p_col not in ('pedidos','gastos') or p_id is null or p_datos is null or jsonb_typeof(p_datos) <> 'object' then
    raise exception 'dato no valido';
  end if;
  insert into public.pollo_docs (col, id, datos) values (p_col, p_id, p_datos)
  on conflict (col, id) do update
    set datos = case when p_mezclar then public.pollo_docs.datos || excluded.datos else excluded.datos end,
        actualizado = now();
end $$;

create or replace function public.pollo_borrar(p_clave text, p_col text, p_id text) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.pollo_ok(p_clave);
  delete from public.pollo_docs where col = p_col and id = p_id;
end $$;

-- Solo se puede usar desde el editor de Supabase (no desde la app).
create or replace function public.pollo_poner_clave(p_clave text) returns text
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if p_clave is null or char_length(p_clave) < 6 then raise exception 'La clave debe tener al menos 6 letras o numeros'; end if;
  if p_clave = 'ESCRIBA-AQUI-LA-CLAVE' then raise exception 'Cambie ESCRIBA-AQUI-LA-CLAVE por la clave que quiera usar'; end if;
  insert into public.pollo_config (k, v) values ('clave', encode(sha256(convert_to('dolly:' || p_clave, 'UTF8')), 'hex'))
  on conflict (k) do update set v = excluded.v;
  return 'Clave guardada';
end $$;

revoke execute on function public.pollo_ok(text) from public, anon, authenticated;
revoke execute on function public.pollo_poner_clave(text) from public, anon, authenticated;
revoke execute on function public.pollo_leer(text) from public;
revoke execute on function public.pollo_guardar(text, text, text, jsonb, boolean) from public;
revoke execute on function public.pollo_borrar(text, text, text) from public;
grant execute on function public.pollo_leer(text) to anon, authenticated;
grant execute on function public.pollo_guardar(text, text, text, jsonb, boolean) to anon, authenticated;
grant execute on function public.pollo_borrar(text, text, text) to anon, authenticated;

notify pgrst, 'reload schema';
