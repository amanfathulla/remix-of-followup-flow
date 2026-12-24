SET search_path = public, pg_catalog;
GRANT USAGE ON SCHEMA public TO authenticated, service_role;
GRANT USAGE ON TYPE public.app_role TO authenticated, service_role;
CREATE OR REPLACE FUNCTION public.has_role(_user_id uuid, _role app_role)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role
  )
$function$;
CREATE OR REPLACE FUNCTION public.is_staff_or_admin(_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = _user_id AND role IN ('admin','staff')
  )
$function$;

CREATE TABLE public.chatbot_credentials (id integer NOT NULL DEFAULT 1, claude_api_key text, openai_api_key text, gemini_api_key text, updated_at timestamp with time zone NOT NULL DEFAULT now());
REVOKE ALL ON TABLE public.chatbot_credentials FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.chatbot_credentials TO service_role;
ALTER TABLE public.chatbot_credentials ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.chatbot_settings (id integer NOT NULL DEFAULT 1, is_active boolean NOT NULL DEFAULT false, ai_provider text NOT NULL DEFAULT 'gemini'::text, model_name text NOT NULL DEFAULT 'google/gemini-2.5-flash'::text, product_knowledge text, tone_instruction text NOT NULL DEFAULT 'Balas mesra dan santai macam admin sebenar, bukan robot. Guna Bahasa Melayu santai. Pisahkan setiap idea dengan ||| supaya boleh dipecahkan kepada beberapa mesej pendek.'::text, api_key_configured boolean NOT NULL DEFAULT false, updated_at timestamp with time zone NOT NULL DEFAULT now(), updated_by uuid);
REVOKE ALL ON TABLE public.chatbot_settings FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.chatbot_settings TO service_role;
GRANT SELECT, UPDATE ON TABLE public.chatbot_settings TO authenticated;
ALTER TABLE public.chatbot_settings ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Admin update chatbot_settings" ON chatbot_settings AS PERMISSIVE FOR UPDATE TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "Staff/admin read chatbot_settings" ON chatbot_settings AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));

CREATE TABLE public.followup_sequences (id uuid NOT NULL DEFAULT gen_random_uuid(), name text NOT NULL, description text, is_active boolean NOT NULL DEFAULT true, created_at timestamp with time zone NOT NULL DEFAULT now(), updated_at timestamp with time zone NOT NULL DEFAULT now(), category text NOT NULL DEFAULT 'prospect'::text);
REVOKE ALL ON TABLE public.followup_sequences FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.followup_sequences TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON TABLE public.followup_sequences TO authenticated;
ALTER TABLE public.followup_sequences ENABLE ROW LEVEL SECURITY;
CREATE POLICY "admin can manage sequences" ON followup_sequences AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "staff can view sequences" ON followup_sequences AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));

CREATE TABLE public.followup_steps (id uuid NOT NULL DEFAULT gen_random_uuid(), sequence_id uuid NOT NULL, step_order integer NOT NULL, day_offset integer NOT NULL, message_template text NOT NULL, created_at timestamp with time zone NOT NULL DEFAULT now(), updated_at timestamp with time zone NOT NULL DEFAULT now(), media_type text, media_url text, media_urls text[] NOT NULL DEFAULT '{}'::text[], spintax_enabled boolean NOT NULL DEFAULT false);
REVOKE ALL ON TABLE public.followup_steps FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.followup_steps TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON TABLE public.followup_steps TO authenticated;
ALTER TABLE public.followup_steps ENABLE ROW LEVEL SECURITY;
CREATE POLICY "admin can manage steps" ON followup_steps AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "staff can view steps" ON followup_steps AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));

CREATE TABLE public.lead_followups (id uuid NOT NULL DEFAULT gen_random_uuid(), lead_id uuid NOT NULL, sequence_id uuid, step_id uuid, step_order integer, day_offset integer, scheduled_at timestamp with time zone NOT NULL, sent_at timestamp with time zone, status text NOT NULL DEFAULT 'pending'::text, provider_message_id text, error_message text, rendered_message text, created_at timestamp with time zone NOT NULL DEFAULT now(), updated_at timestamp with time zone NOT NULL DEFAULT now(), sender_id_used uuid);
REVOKE ALL ON TABLE public.lead_followups FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.lead_followups TO service_role;
GRANT INSERT, SELECT, UPDATE ON TABLE public.lead_followups TO authenticated;
ALTER TABLE public.lead_followups ENABLE ROW LEVEL SECURITY;
CREATE POLICY "staff can insert followups" ON lead_followups AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (is_staff_or_admin(auth.uid()));
CREATE POLICY "staff can update followups" ON lead_followups AS PERMISSIVE FOR UPDATE TO authenticated USING (is_staff_or_admin(auth.uid()));
CREATE POLICY "staff can view followups" ON lead_followups AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));

CREATE TABLE public.lead_messages (id uuid NOT NULL DEFAULT gen_random_uuid(), lead_id uuid NOT NULL, sender_id uuid, direction text NOT NULL, message_type text NOT NULL DEFAULT 'text'::text, content text, media_url text, is_read boolean NOT NULL DEFAULT false, provider_message_id text, created_at timestamp with time zone NOT NULL DEFAULT now());
REVOKE ALL ON TABLE public.lead_messages FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.lead_messages TO service_role;
GRANT INSERT, SELECT, UPDATE ON TABLE public.lead_messages TO authenticated;
ALTER TABLE public.lead_messages ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Staff/admin insert lead_messages" ON lead_messages AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (is_staff_or_admin(auth.uid()));
CREATE POLICY "Staff/admin read lead_messages" ON lead_messages AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));
CREATE POLICY "Staff/admin update lead_messages" ON lead_messages AS PERMISSIVE FOR UPDATE TO authenticated USING (is_staff_or_admin(auth.uid())) WITH CHECK (is_staff_or_admin(auth.uid()));

CREATE TABLE public.leads (id uuid NOT NULL DEFAULT gen_random_uuid(), name text NOT NULL, phone text NOT NULL, product text, notes text, followup_sequence_id uuid, followup_status text NOT NULL DEFAULT 'active'::text, created_by uuid, created_at timestamp with time zone NOT NULL DEFAULT now(), updated_at timestamp with time zone NOT NULL DEFAULT now(), assigned_sender_id uuid, chatbot_paused boolean NOT NULL DEFAULT false, whatsapp_name text, whatsapp_pp_url text, car_model text, lead_type text NOT NULL DEFAULT 'prospect'::text);
REVOKE ALL ON TABLE public.leads FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.leads TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON TABLE public.leads TO authenticated;
ALTER TABLE public.leads ENABLE ROW LEVEL SECURITY;
CREATE POLICY "admin can delete leads" ON leads AS PERMISSIVE FOR DELETE TO authenticated USING (has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "staff can insert leads" ON leads AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (is_staff_or_admin(auth.uid()));
CREATE POLICY "staff can update leads" ON leads AS PERMISSIVE FOR UPDATE TO authenticated USING (is_staff_or_admin(auth.uid()));
CREATE POLICY "staff can view leads" ON leads AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));

CREATE TABLE public.whatsapp_api_logs (id uuid NOT NULL DEFAULT gen_random_uuid(), endpoint text NOT NULL, method text NOT NULL DEFAULT 'POST'::text, phone text, sender text, request_body jsonb, response_status integer, response_body text, ok boolean NOT NULL DEFAULT false, error_message text, lead_id uuid, followup_id uuid, sender_id uuid, duration_ms integer, created_at timestamp with time zone NOT NULL DEFAULT now());
REVOKE ALL ON TABLE public.whatsapp_api_logs FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.whatsapp_api_logs TO service_role;
GRANT SELECT ON TABLE public.whatsapp_api_logs TO authenticated;
ALTER TABLE public.whatsapp_api_logs ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Staff/admin boleh lihat log API" ON whatsapp_api_logs AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));

CREATE TABLE public.whatsapp_credentials (id integer NOT NULL DEFAULT 1, api_key text, sender_number text, updated_by uuid, updated_at timestamp with time zone NOT NULL DEFAULT now());
REVOKE ALL ON TABLE public.whatsapp_credentials FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.whatsapp_credentials TO service_role;
ALTER TABLE public.whatsapp_credentials ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.whatsapp_send_windows (id uuid NOT NULL DEFAULT gen_random_uuid(), day_of_week smallint NOT NULL, is_enabled boolean NOT NULL DEFAULT true, start_time time without time zone NOT NULL DEFAULT '09:00:00'::time without time zone, end_time time without time zone NOT NULL DEFAULT '21:00:00'::time without time zone, created_at timestamp with time zone NOT NULL DEFAULT now(), updated_at timestamp with time zone NOT NULL DEFAULT now());
REVOKE ALL ON TABLE public.whatsapp_send_windows FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.whatsapp_send_windows TO service_role;
GRANT INSERT, SELECT, UPDATE ON TABLE public.whatsapp_send_windows TO authenticated;
ALTER TABLE public.whatsapp_send_windows ENABLE ROW LEVEL SECURITY;
CREATE POLICY "admin insert send windows" ON whatsapp_send_windows AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "admin update send windows" ON whatsapp_send_windows AS PERMISSIVE FOR UPDATE TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "staff/admin read send windows" ON whatsapp_send_windows AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));

CREATE TABLE public.whatsapp_senders (id uuid NOT NULL DEFAULT gen_random_uuid(), label text NOT NULL, phone_number text NOT NULL, is_active boolean NOT NULL DEFAULT true, gap_seconds integer NOT NULL DEFAULT 5, daily_limit integer NOT NULL DEFAULT 200, current_lead_count integer NOT NULL DEFAULT 0, last_sent_at timestamp with time zone, created_at timestamp with time zone NOT NULL DEFAULT now(), updated_at timestamp with time zone NOT NULL DEFAULT now(), connection_status text NOT NULL DEFAULT 'unknown'::text, last_checked_at timestamp with time zone, consecutive_failures integer NOT NULL DEFAULT 0, typing_seconds integer NOT NULL DEFAULT 1, stopper_enabled boolean NOT NULL DEFAULT false, batch_size integer NOT NULL DEFAULT 50, rest_minutes integer NOT NULL DEFAULT 60, resume_at timestamp with time zone);
REVOKE ALL ON TABLE public.whatsapp_senders FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.whatsapp_senders TO service_role;
GRANT DELETE, INSERT, SELECT, UPDATE ON TABLE public.whatsapp_senders TO authenticated;
ALTER TABLE public.whatsapp_senders ENABLE ROW LEVEL SECURITY;
CREATE POLICY "admin write senders" ON whatsapp_senders AS PERMISSIVE FOR ALL TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "staff/admin read senders" ON whatsapp_senders AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));

CREATE TABLE public.whatsapp_settings (id integer NOT NULL DEFAULT 1, automation_enabled boolean NOT NULL DEFAULT false, sender_number text, api_key_configured boolean NOT NULL DEFAULT false, updated_at timestamp with time zone NOT NULL DEFAULT now(), send_timezone text NOT NULL DEFAULT 'Asia/Kuala_Lumpur'::text);
REVOKE ALL ON TABLE public.whatsapp_settings FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.whatsapp_settings TO service_role;
GRANT SELECT, UPDATE ON TABLE public.whatsapp_settings TO authenticated;
ALTER TABLE public.whatsapp_settings ENABLE ROW LEVEL SECURITY;
CREATE POLICY "admin can update settings" ON whatsapp_settings AS PERMISSIVE FOR UPDATE TO authenticated USING (has_role(auth.uid(), 'admin'::app_role)) WITH CHECK (has_role(auth.uid(), 'admin'::app_role));
CREATE POLICY "staff can view settings" ON whatsapp_settings AS PERMISSIVE FOR SELECT TO authenticated USING (is_staff_or_admin(auth.uid()));

ALTER TABLE chatbot_credentials ADD CONSTRAINT chatbot_credentials_id_check CHECK ((id = 1));
ALTER TABLE chatbot_credentials ADD CONSTRAINT chatbot_credentials_pkey PRIMARY KEY (id);
ALTER TABLE chatbot_settings ADD CONSTRAINT chatbot_settings_ai_provider_check CHECK ((ai_provider = ANY (ARRAY['claude'::text, 'openai'::text, 'gemini'::text, 'lovable'::text])));
ALTER TABLE chatbot_settings ADD CONSTRAINT chatbot_settings_id_check CHECK ((id = 1));
ALTER TABLE chatbot_settings ADD CONSTRAINT chatbot_settings_pkey PRIMARY KEY (id);
ALTER TABLE followup_sequences ADD CONSTRAINT followup_sequences_pkey PRIMARY KEY (id);
ALTER TABLE followup_steps ADD CONSTRAINT followup_steps_max_five_images CHECK ((cardinality(media_urls) <= 5));
ALTER TABLE followup_steps ADD CONSTRAINT followup_steps_media_type_check CHECK (((media_type IS NULL) OR (media_type = ANY (ARRAY['image'::text, 'video'::text, 'audio'::text, 'document'::text]))));
ALTER TABLE followup_steps ADD CONSTRAINT followup_steps_pkey PRIMARY KEY (id);
ALTER TABLE lead_followups ADD CONSTRAINT lead_followups_pkey PRIMARY KEY (id);
ALTER TABLE lead_messages ADD CONSTRAINT lead_messages_direction_check CHECK ((direction = ANY (ARRAY['inbound'::text, 'outbound'::text])));
ALTER TABLE lead_messages ADD CONSTRAINT lead_messages_message_type_check CHECK ((message_type = ANY (ARRAY['text'::text, 'image'::text, 'video'::text, 'audio'::text, 'document'::text])));
ALTER TABLE lead_messages ADD CONSTRAINT lead_messages_pkey PRIMARY KEY (id);
ALTER TABLE leads ADD CONSTRAINT leads_phone_unique UNIQUE (phone);
ALTER TABLE leads ADD CONSTRAINT leads_pkey PRIMARY KEY (id);
ALTER TABLE whatsapp_api_logs ADD CONSTRAINT whatsapp_api_logs_pkey PRIMARY KEY (id);
ALTER TABLE whatsapp_credentials ADD CONSTRAINT single_cred_row CHECK ((id = 1));
ALTER TABLE whatsapp_credentials ADD CONSTRAINT whatsapp_credentials_pkey PRIMARY KEY (id);
ALTER TABLE whatsapp_send_windows ADD CONSTRAINT whatsapp_send_windows_day_of_week_key UNIQUE (day_of_week);
ALTER TABLE whatsapp_send_windows ADD CONSTRAINT whatsapp_send_windows_pkey PRIMARY KEY (id);
ALTER TABLE whatsapp_senders ADD CONSTRAINT whatsapp_senders_phone_number_key UNIQUE (phone_number);
ALTER TABLE whatsapp_senders ADD CONSTRAINT whatsapp_senders_pkey PRIMARY KEY (id);
ALTER TABLE whatsapp_settings ADD CONSTRAINT single_row CHECK ((id = 1));
ALTER TABLE whatsapp_settings ADD CONSTRAINT whatsapp_settings_pkey PRIMARY KEY (id);
ALTER TABLE followup_steps ADD CONSTRAINT followup_steps_sequence_id_fkey FOREIGN KEY (sequence_id) REFERENCES followup_sequences(id) ON DELETE CASCADE;
ALTER TABLE lead_followups ADD CONSTRAINT lead_followups_lead_id_fkey FOREIGN KEY (lead_id) REFERENCES leads(id) ON DELETE CASCADE;
ALTER TABLE lead_followups ADD CONSTRAINT lead_followups_sender_id_used_fkey FOREIGN KEY (sender_id_used) REFERENCES whatsapp_senders(id) ON DELETE SET NULL;
ALTER TABLE lead_followups ADD CONSTRAINT lead_followups_sequence_id_fkey FOREIGN KEY (sequence_id) REFERENCES followup_sequences(id) ON DELETE SET NULL;
ALTER TABLE lead_followups ADD CONSTRAINT lead_followups_step_id_fkey FOREIGN KEY (step_id) REFERENCES followup_steps(id) ON DELETE SET NULL;
ALTER TABLE lead_messages ADD CONSTRAINT lead_messages_lead_id_fkey FOREIGN KEY (lead_id) REFERENCES leads(id) ON DELETE CASCADE;
ALTER TABLE lead_messages ADD CONSTRAINT lead_messages_sender_id_fkey FOREIGN KEY (sender_id) REFERENCES whatsapp_senders(id) ON DELETE SET NULL;
ALTER TABLE leads ADD CONSTRAINT leads_assigned_sender_id_fkey FOREIGN KEY (assigned_sender_id) REFERENCES whatsapp_senders(id) ON DELETE SET NULL;
ALTER TABLE leads ADD CONSTRAINT leads_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;
ALTER TABLE leads ADD CONSTRAINT leads_followup_sequence_id_fkey FOREIGN KEY (followup_sequence_id) REFERENCES followup_sequences(id) ON DELETE SET NULL;
ALTER TABLE whatsapp_credentials ADD CONSTRAINT whatsapp_credentials_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES auth.users(id) ON DELETE SET NULL;
CREATE INDEX idx_followup_steps_sequence ON public.followup_steps USING btree (sequence_id, step_order);
CREATE INDEX idx_lead_followups_lead ON public.lead_followups USING btree (lead_id);
CREATE INDEX idx_lead_followups_sender_sent ON public.lead_followups USING btree (sender_id_used, sent_at);
CREATE INDEX idx_lead_followups_status_scheduled ON public.lead_followups USING btree (status, scheduled_at);
CREATE INDEX idx_lead_messages_lead ON public.lead_messages USING btree (lead_id, created_at DESC);
CREATE INDEX idx_lead_messages_sender ON public.lead_messages USING btree (sender_id, created_at DESC);
CREATE INDEX idx_leads_assigned_sender ON public.leads USING btree (assigned_sender_id);
CREATE INDEX idx_leads_created ON public.leads USING btree (created_at DESC);
CREATE INDEX idx_leads_status ON public.leads USING btree (followup_status);
CREATE INDEX idx_wa_api_logs_created_at ON public.whatsapp_api_logs USING btree (created_at DESC);
CREATE INDEX idx_wa_api_logs_ok ON public.whatsapp_api_logs USING btree (ok, created_at DESC);
CREATE UNIQUE INDEX lead_followups_lead_step_uidx ON public.lead_followups USING btree (lead_id, step_id) WHERE (step_id IS NOT NULL);

CREATE OR REPLACE FUNCTION public.assign_lead_sender()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  chosen UUID;
BEGIN
  IF NEW.assigned_sender_id IS NULL THEN
    SELECT id INTO chosen
      FROM public.whatsapp_senders
     WHERE is_active = true
     ORDER BY current_lead_count ASC, created_at ASC
     LIMIT 1
     FOR UPDATE SKIP LOCKED;
    NEW.assigned_sender_id := chosen;
  END IF;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.bootstrap_first_admin()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.user_roles WHERE role = 'admin') THEN
    INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'admin');
  ELSE
    INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'staff');
  END IF;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.bump_sender_count()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF TG_OP = 'INSERT' AND NEW.assigned_sender_id IS NOT NULL THEN
    UPDATE public.whatsapp_senders
       SET current_lead_count = current_lead_count + 1
     WHERE id = NEW.assigned_sender_id;
  ELSIF TG_OP = 'DELETE' AND OLD.assigned_sender_id IS NOT NULL THEN
    UPDATE public.whatsapp_senders
       SET current_lead_count = GREATEST(current_lead_count - 1, 0)
     WHERE id = OLD.assigned_sender_id;
  ELSIF TG_OP = 'UPDATE' AND NEW.assigned_sender_id IS DISTINCT FROM OLD.assigned_sender_id THEN
    IF OLD.assigned_sender_id IS NOT NULL THEN
      UPDATE public.whatsapp_senders
         SET current_lead_count = GREATEST(current_lead_count - 1, 0)
       WHERE id = OLD.assigned_sender_id;
    END IF;
    IF NEW.assigned_sender_id IS NOT NULL THEN
      UPDATE public.whatsapp_senders
         SET current_lead_count = current_lead_count + 1
       WHERE id = NEW.assigned_sender_id;
    END IF;
  END IF;
  RETURN NULL;
END;
$function$;
CREATE OR REPLACE FUNCTION public.cancel_pending_on_status_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.followup_status <> 'active' AND (OLD.followup_status IS DISTINCT FROM NEW.followup_status) THEN
    UPDATE public.lead_followups
       SET status = 'cancelled', updated_at = now()
     WHERE lead_id = NEW.id AND status = 'pending';
  END IF;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.generate_lead_followups()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  step RECORD;
  seq_id UUID;
  want_cat TEXT;
BEGIN
  want_cat := CASE WHEN NEW.lead_type = 'converted' THEN 'customer' ELSE 'prospect' END;
  seq_id := COALESCE(
    NEW.followup_sequence_id,
    (SELECT id FROM public.followup_sequences
      WHERE is_active = true AND category = want_cat
      ORDER BY created_at LIMIT 1)
  );
  IF seq_id IS NULL THEN
    RETURN NEW;
  END IF;
  IF NEW.followup_sequence_id IS NULL THEN
    UPDATE public.leads SET followup_sequence_id = seq_id WHERE id = NEW.id;
  END IF;
  FOR step IN
    SELECT * FROM public.followup_steps
    WHERE sequence_id = seq_id
    ORDER BY step_order
  LOOP
    INSERT INTO public.lead_followups
      (lead_id, sequence_id, step_id, step_order, day_offset, scheduled_at)
    VALUES
      (NEW.id, seq_id, step.id, step.step_order, step.day_offset,
       NEW.created_at + (step.day_offset || ' days')::interval);
  END LOOP;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.leads_normalize_phone()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  NEW.phone := public.normalize_my_phone(NEW.phone);
  NEW.updated_at := now();
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.leads_validate_type()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.lead_type NOT IN ('prospect','converted') THEN
    RAISE EXCEPTION 'lead_type must be prospect or converted';
  END IF;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.normalize_my_phone(raw text)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  digits TEXT;
BEGIN
  IF raw IS NULL THEN RETURN NULL; END IF;
  digits := regexp_replace(raw, '\D', '', 'g');
  IF digits = '' THEN RETURN NULL; END IF;
  IF left(digits, 2) = '60' THEN
    RETURN digits;
  ELSIF left(digits, 1) = '0' THEN
    RETURN '60' || substring(digits from 2);
  ELSE
    RETURN '60' || digits;
  END IF;
END;
$function$;
CREATE OR REPLACE FUNCTION public.senders_normalize_phone()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  NEW.phone_number := public.normalize_my_phone(NEW.phone_number);
  NEW.updated_at := now();
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.sequences_validate_category()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.category NOT IN ('prospect','customer') THEN
    RAISE EXCEPTION 'category must be prospect or customer';
  END IF;
  RETURN NEW;
END;
$function$;
CREATE OR REPLACE FUNCTION public.sync_step_delete()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  UPDATE public.lead_followups
     SET status = 'cancelled', step_id = NULL, updated_at = now()
   WHERE step_id = OLD.id
     AND sent_at IS NULL;
  UPDATE public.lead_followups
     SET step_id = NULL, updated_at = now()
   WHERE step_id = OLD.id;
  RETURN OLD;
END;
$function$;
CREATE OR REPLACE FUNCTION public.sync_step_insert()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  INSERT INTO public.lead_followups
    (lead_id, sequence_id, step_id, step_order, day_offset, scheduled_at, status)
  SELECT l.id, NEW.sequence_id, NEW.id, NEW.step_order, NEW.day_offset,
         l.created_at + (NEW.day_offset || ' days')::interval,
         CASE WHEN l.followup_status = 'active' THEN 'pending' ELSE 'cancelled' END
    FROM public.leads l
   WHERE l.followup_sequence_id = NEW.sequence_id
  ON CONFLICT (lead_id, step_id) WHERE step_id IS NOT NULL DO NOTHING;
  RETURN NULL;
END;
$function$;
CREATE OR REPLACE FUNCTION public.sync_step_update()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  UPDATE public.lead_followups f
     SET step_order = NEW.step_order,
         day_offset = NEW.day_offset,
         scheduled_at = CASE
           WHEN NEW.day_offset IS DISTINCT FROM OLD.day_offset
             THEN l.created_at + (NEW.day_offset || ' days')::interval
           ELSE f.scheduled_at END,
         updated_at = now()
     FROM public.leads l
   WHERE f.lead_id = l.id
     AND f.step_id = NEW.id
     AND f.sent_at IS NULL
     AND f.status IN ('pending','failed');
  RETURN NULL;
END;
$function$;
CREATE OR REPLACE FUNCTION public.touch_send_windows()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION assign_lead_sender() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION assign_lead_sender() TO anon;
GRANT EXECUTE ON FUNCTION assign_lead_sender() TO authenticated;
GRANT EXECUTE ON FUNCTION assign_lead_sender() TO service_role;
REVOKE ALL ON FUNCTION bootstrap_first_admin() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION bootstrap_first_admin() TO service_role;
REVOKE ALL ON FUNCTION bump_sender_count() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION bump_sender_count() TO anon;
GRANT EXECUTE ON FUNCTION bump_sender_count() TO authenticated;
GRANT EXECUTE ON FUNCTION bump_sender_count() TO service_role;
REVOKE ALL ON FUNCTION cancel_pending_on_status_change() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION cancel_pending_on_status_change() TO service_role;
REVOKE ALL ON FUNCTION generate_lead_followups() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION generate_lead_followups() TO service_role;
REVOKE ALL ON FUNCTION has_role(uuid,app_role) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION has_role(uuid,app_role) TO authenticated;
GRANT EXECUTE ON FUNCTION has_role(uuid,app_role) TO service_role;
REVOKE ALL ON FUNCTION is_staff_or_admin(uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION is_staff_or_admin(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION is_staff_or_admin(uuid) TO service_role;
REVOKE ALL ON FUNCTION leads_normalize_phone() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION leads_normalize_phone() TO anon;
GRANT EXECUTE ON FUNCTION leads_normalize_phone() TO authenticated;
GRANT EXECUTE ON FUNCTION leads_normalize_phone() TO service_role;
REVOKE ALL ON FUNCTION leads_validate_type() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION leads_validate_type() TO anon;
GRANT EXECUTE ON FUNCTION leads_validate_type() TO authenticated;
GRANT EXECUTE ON FUNCTION leads_validate_type() TO service_role;
REVOKE ALL ON FUNCTION normalize_my_phone(text) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION normalize_my_phone(text) TO anon;
GRANT EXECUTE ON FUNCTION normalize_my_phone(text) TO authenticated;
GRANT EXECUTE ON FUNCTION normalize_my_phone(text) TO service_role;
REVOKE ALL ON FUNCTION senders_normalize_phone() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION senders_normalize_phone() TO anon;
GRANT EXECUTE ON FUNCTION senders_normalize_phone() TO authenticated;
GRANT EXECUTE ON FUNCTION senders_normalize_phone() TO service_role;
REVOKE ALL ON FUNCTION sequences_validate_category() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION sequences_validate_category() TO anon;
GRANT EXECUTE ON FUNCTION sequences_validate_category() TO authenticated;
GRANT EXECUTE ON FUNCTION sequences_validate_category() TO service_role;
REVOKE ALL ON FUNCTION sync_step_delete() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION sync_step_delete() TO anon;
GRANT EXECUTE ON FUNCTION sync_step_delete() TO authenticated;
GRANT EXECUTE ON FUNCTION sync_step_delete() TO service_role;
REVOKE ALL ON FUNCTION sync_step_insert() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION sync_step_insert() TO anon;
GRANT EXECUTE ON FUNCTION sync_step_insert() TO authenticated;
GRANT EXECUTE ON FUNCTION sync_step_insert() TO service_role;
REVOKE ALL ON FUNCTION sync_step_update() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION sync_step_update() TO anon;
GRANT EXECUTE ON FUNCTION sync_step_update() TO authenticated;
GRANT EXECUTE ON FUNCTION sync_step_update() TO service_role;
REVOKE ALL ON FUNCTION touch_send_windows() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION touch_send_windows() TO anon;
GRANT EXECUTE ON FUNCTION touch_send_windows() TO authenticated;
GRANT EXECUTE ON FUNCTION touch_send_windows() TO service_role;

CREATE TRIGGER trg_sequences_validate_category BEFORE INSERT OR UPDATE ON public.followup_sequences FOR EACH ROW EXECUTE FUNCTION sequences_validate_category();
CREATE TRIGGER trg_sync_step_delete BEFORE DELETE ON public.followup_steps FOR EACH ROW EXECUTE FUNCTION sync_step_delete();
CREATE TRIGGER trg_sync_step_insert AFTER INSERT ON public.followup_steps FOR EACH ROW EXECUTE FUNCTION sync_step_insert();
CREATE TRIGGER trg_sync_step_update AFTER UPDATE ON public.followup_steps FOR EACH ROW EXECUTE FUNCTION sync_step_update();
CREATE TRIGGER trg_cancel_pending_on_status_change AFTER UPDATE OF followup_status ON public.leads FOR EACH ROW EXECUTE FUNCTION cancel_pending_on_status_change();
CREATE TRIGGER trg_generate_followups AFTER INSERT ON public.leads FOR EACH ROW EXECUTE FUNCTION generate_lead_followups();
CREATE TRIGGER trg_leads_assign_sender BEFORE INSERT ON public.leads FOR EACH ROW EXECUTE FUNCTION assign_lead_sender();
CREATE TRIGGER trg_leads_bump_sender_del AFTER DELETE ON public.leads FOR EACH ROW EXECUTE FUNCTION bump_sender_count();
CREATE TRIGGER trg_leads_bump_sender_ins AFTER INSERT ON public.leads FOR EACH ROW EXECUTE FUNCTION bump_sender_count();
CREATE TRIGGER trg_leads_bump_sender_upd AFTER UPDATE OF assigned_sender_id ON public.leads FOR EACH ROW EXECUTE FUNCTION bump_sender_count();
CREATE TRIGGER trg_leads_normalize_phone BEFORE INSERT OR UPDATE ON public.leads FOR EACH ROW EXECUTE FUNCTION leads_normalize_phone();
CREATE TRIGGER trg_leads_validate_type BEFORE INSERT OR UPDATE ON public.leads FOR EACH ROW EXECUTE FUNCTION leads_validate_type();
CREATE TRIGGER trg_touch_send_windows BEFORE UPDATE ON public.whatsapp_send_windows FOR EACH ROW EXECUTE FUNCTION touch_send_windows();
CREATE TRIGGER trg_senders_normalize BEFORE INSERT OR UPDATE ON public.whatsapp_senders FOR EACH ROW EXECUTE FUNCTION senders_normalize_phone();

GRANT SELECT ON TABLE public.user_roles TO authenticated;
GRANT ALL ON TABLE public.user_roles TO service_role;
