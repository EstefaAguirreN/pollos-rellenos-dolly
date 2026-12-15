-- Pollos Rellenos Dolly · fotos de facturas (solo se llega a ellas con la clave del negocio)
create table if not exists public.pollo_fotos (
  id text primary key check (char_length(id) between 1 and 64),
  datos text not null check (char_length(datos) <= 1200000 and datos like 'data:image/jpeg;base64,%'),
  creado timestamptz not null default now()
);
alter table public.pollo_fotos enable row level security;
revoke all on public.pollo_fotos from anon, authenticated;

create or replace function public.pollo_foto_guardar(p_clave text, p_id text, p_datos text) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.pollo_ok(p_clave);
  insert into public.pollo_fotos (id, datos) values (p_id, p_datos)
  on conflict (id) do update set datos = excluded.datos;
end $$;

create or replace function public.pollo_foto_ver(p_clave text, p_id text) returns text
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.pollo_ok(p_clave);
  return (select datos from public.pollo_fotos where id = p_id);
end $$;

revoke execute on function public.pollo_foto_guardar(text, text, text) from public;
revoke execute on function public.pollo_foto_ver(text, text) from public;
grant execute on function public.pollo_foto_guardar(text, text, text) to anon, authenticated;
grant execute on function public.pollo_foto_ver(text, text) to anon, authenticated;
notify pgrst, 'reload schema';
