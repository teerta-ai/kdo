-- Helper schema: not exposed through the Supabase API.
create schema if not exists private;
revoke all on schema private from public;
revoke all on schema private from anon, authenticated;

-- Mirror frontend normalizeText(): trim whitespace and uppercase.
create or replace function private.normalize_text(value text)
returns text
language sql
immutable
set search_path = ''
as $$
  select upper(btrim(coalesce(value, ''), E' \t\n\r\f\v'));
$$;

-- Mirror frontend formatNoPol(): groups letters, digits (max 4), letters (max 3)
-- with dashes, ignoring other characters. Falls back to raw.slice(0, 13) like JS.
create or replace function private.format_no_pol(value text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  raw text := regexp_replace(private.normalize_text(value), '[^A-Z0-9]', '', 'g');
  letters1 text := '';
  digits text := '';
  letters2 text := '';
  i integer := 1;
  ch text;
  out_text text;
begin
  while i <= length(raw) loop
    ch := substring(raw from i for 1);
    exit when ch !~ '^[A-Z]$' or length(letters1) >= 2 or length(digits) > 0;
    letters1 := letters1 || ch;
    i := i + 1;
  end loop;

  while i <= length(raw) loop
    ch := substring(raw from i for 1);
    exit when ch !~ '^[0-9]$' or length(digits) >= 4;
    digits := digits || ch;
    i := i + 1;
  end loop;

  while i <= length(raw) loop
    ch := substring(raw from i for 1);
    exit when ch !~ '^[A-Z]$' or length(letters2) >= 3;
    letters2 := letters2 || ch;
    i := i + 1;
  end loop;

  out_text := letters1;
  if length(digits) > 0 then
    out_text := out_text || (case when out_text <> '' then '-' else '' end) || digits;
  end if;
  if length(letters2) > 0 then
    out_text := out_text || '-' || letters2;
  end if;

  if length(digits) = 0 and length(letters2) = 0 and length(raw) > length(letters1) then
    return left(raw, 13);
  end if;

  return out_text;
end;
$$;

-- Mirror frontend formatNoAset(): 1-15 digits get an ASSET prefix.
create or replace function private.format_no_aset(value text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when raw ~ '^[0-9]{1,15}$' then 'ASSET' || raw
    else raw
  end
  from (select private.normalize_text(value) as raw) s;
$$;

revoke all on function private.normalize_text(text) from public, anon, authenticated;
revoke all on function private.format_no_pol(text) from public, anon, authenticated;
revoke all on function private.format_no_aset(text) from public, anon, authenticated;
