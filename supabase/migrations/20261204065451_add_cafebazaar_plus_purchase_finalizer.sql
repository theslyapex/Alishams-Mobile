CREATE OR REPLACE FUNCTION public.finalize_cafebazaar_plus_purchase(p_purchase_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  p public.plus_purchase_records%rowtype;
  m public.plus_memberships%rowtype;
  n integer;
  s timestamptz;
  e timestamptz;
  pct integer;
  current_active boolean;
BEGIN
  SELECT * INTO p FROM public.plus_purchase_records WHERE id = p_purchase_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'purchase_not_found'; END IF;
  IF p.payment_provider <> 'cafebazaar' THEN RAISE EXCEPTION 'invalid_provider'; END IF;
  IF p.payment_status = 'paid' THEN
    RETURN jsonb_build_object('ok', true, 'duplicate', true, 'starts_at', p.starts_at, 'ends_at', p.ends_at);
  END IF;
  IF p.payment_status <> 'pending' THEN RAISE EXCEPTION 'invalid_purchase_state'; END IF;

  INSERT INTO public.plus_memberships(user_id,email,status,starts_at,ends_at,purchase_count,discount_percent,last_purchase_at,updated_at)
  VALUES(p.user_id,p.email,'inactive',NULL,NULL,0,10,NULL,now())
  ON CONFLICT(user_id) DO NOTHING;

  SELECT * INTO m FROM public.plus_memberships WHERE user_id = p.user_id FOR UPDATE;
  n := m.purchase_count + 1;
  pct := CASE WHEN n >= 3 THEN 18 ELSE 10 END;
  current_active := m.status = 'active' AND m.starts_at IS NOT NULL AND m.starts_at <= now() AND m.ends_at > now();
  IF current_active THEN s := m.ends_at; ELSE s := now(); END IF;
  e := s + interval '30 days';

  UPDATE public.plus_memberships
  SET email=p.email,status='active',starts_at=s,ends_at=e,purchase_count=n,
      discount_percent=pct,last_purchase_at=now(),updated_at=now()
  WHERE user_id=p.user_id;

  UPDATE public.plus_purchase_records
  SET payment_status='paid',paid_at=now(),reviewed_at=now(),
      discount_percent=pct,starts_at=s,ends_at=e
  WHERE id=p.id;

  RETURN jsonb_build_object('ok',true,'duplicate',false,'purchase_count',n,
    'discount_percent',pct,'starts_at',s,'ends_at',e);
END;
$function$;

REVOKE ALL ON FUNCTION public.finalize_cafebazaar_plus_purchase(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.finalize_cafebazaar_plus_purchase(uuid) TO service_role;
