CREATE INDEX idx_lead_followups_sequence ON public.lead_followups USING btree (sequence_id);
CREATE INDEX idx_lead_followups_step ON public.lead_followups USING btree (step_id);
CREATE INDEX idx_leads_created_by ON public.leads USING btree (created_by);
CREATE INDEX idx_leads_followup_sequence ON public.leads USING btree (followup_sequence_id);
CREATE INDEX idx_wa_credentials_updated_by ON public.whatsapp_credentials USING btree (updated_by);