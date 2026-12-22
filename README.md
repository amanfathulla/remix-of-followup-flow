# Remix of Followup Flow

Prompt untuk Lovable — WhatsApp Followup Automation (ustazai.my Integration)

Konteks

Sistem CRM sedia ada (ACS Legacy CRM) perlu ditambah dengan feature automation WhatsApp followup. Bila lead baru masuk ke dalam CRM, sistem akan auto-generate jadual followup mengikut sequence yang ditetapkan (contoh: 10 kali dalam sebulan), dan hantar mesej WhatsApp secara automatik pada tarikh yang dijadualkan menggunakan ustazai.my API.

API Reference — ustazai.my Send Message

Method: POST
Endpoint: https://ustazai.my/send-message
Content-Type: application/json

Body:
{
  "api_key": "[API_KEY]",
  "sender": "[NOMBOR_DEVICE_WHATSAPP_ANDA]",
  "number": "60172888xxxx",
  "message": "Teks mesej"
}


Nota: guna WhatsApp biasa (bukan WhatsApp Business) pada device yang di-connect untuk kestabilan lebih baik, ikut saranan rasmi ustazai.my.

1. Database Schema (Supabase)

Cipta table-table berikut:

followup_sequences

Menyimpan template sequence followup (boleh ada lebih dari satu sequence, contoh: "Standard Lead", "VIP Lead").

create table followup_sequences (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  is_active boolean default true,
  created_at timestamptz default now()
);


followup_steps

Setiap step dalam satu sequence — hari ke berapa, dan mesej apa.

create table followup_steps (
  id uuid primary key default gen_random_uuid(),
  sequence_id uuid references followup_sequences(id) on delete cascade,
  step_order int not null,
  day_offset int not null, -- contoh: 0, 3, 7, 10, 14, 17, 21, 24, 27, 30
  message_template text not null, -- boleh guna placeholder {{nama}}, {{produk}}
  created_at timestamptz default now()
);


lead_followups

Rekod jadual followup untuk setiap lead — ini yang cron job akan check setiap hari.

create table lead_followups (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid references leads(id) on delete cascade,
  sequence_id uuid references followup_sequences(id),
  step_id uuid references followup_steps(id),
  scheduled_at timestamptz not null,
  sent_at timestamptz,
  status text default 'pending', -- pending | sent | failed | cancelled
  wablas_message_id text,
  error_message text,
  created_at timestamptz default now()
);

create index idx_lead_followups_status_scheduled
  on lead_followups (status, scheduled_at);


Kemaskini table leads sedia ada

Tambah column untuk track sequence yang di-assign dan status followup:

alter table leads add column followup_sequence_id uuid references followup_sequences(id);
alter table leads add column followup_status text default 'active'; -- active | replied | converted | stopped


2. Trigger — Auto-generate Followup Bila Lead Baru Masuk

Cipta database function + trigger yang run bila row baru masuk table leads:

create or replace function generate_lead_followups()
returns trigger as $$
declare
  step record;
  default_sequence_id uuid;
begin
  -- guna sequence yang di-set pada lead, atau default sequence yang is_active
  default_sequence_id := coalesce(
    new.followup_sequence_id,
    (select id from followup_sequences where is_active = true limit 1)
  );

  if default_sequence_id is not null then
    for step in
      select * from followup_steps
      where sequence_id = default_sequence_id
      order by step_order
    loop
      insert into lead_followups (lead_id, sequence_id, step_id, scheduled_at)
      values (
        new.id,
        default_sequence_id,
        step.id,
        new.created_at + (step.day_offset || ' days')::interval
      );
    end loop;
  end if;

  return new;
end;
$$ language plpgsql;

create trigger trg_generate_followups
after insert on leads
for each row execute function generate_lead_followups();


3. Edge Function — Hantar Mesej Melalui ustazai.my (Dijalankan oleh Cron)

Cipta Supabase Edge Function send-followups yang run setiap jam (guna pg_cron + pg_net, atau Supabase Scheduled Function).

Logik:

Query lead_followups where status = 'pending' dan scheduled_at <= now()

Untuk setiap rekod, ambil data lead (nama, no. telefon) dan message_template

Replace placeholder dalam template (contoh {{nama}} → nama sebenar lead)

Panggil ustazai.my API untuk hantar mesej

Update status jadi sent (simpan message_id/response) atau failed (simpan error_message)

Skip jika lead punya followup_status bukan active (contoh: dah replied atau converted)

ustazai.my API call:

POST https://ustazai.my/send-message
Content-Type: application/json

Body:
{
  "api_key": "[USTAZAI_API_KEY]",
  "sender": "[NOMBOR_DEVICE_ANDA]",
  "number": "60172888xxxx",
  "message": "Teks mesej yang dah di-replace placeholder"
}


Contoh kod dalam Edge Function (Deno/TypeScript):

const response = await fetch("https://ustazai.my/send-message", {
  method: "POST",
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify({
    api_key: Deno.env.get("USTAZAI_API_KEY"),
    sender: Deno.env.get("USTAZAI_SENDER_NUMBER"),
    number: leadPhoneNumber, // format: 60172888xxxx (tiada +, tiada simbol)
    message: personalizedMessage,
  }),
});

const result = await response.json();


Simpan USTAZAI_API_KEY dan USTAZAI_SENDER_NUMBER dalam Supabase secrets/environment variables — jangan hardcode dalam kod.

Format nombor telefon: Pastikan nombor lead disimpan/diformat sebagai 60xxxxxxxxx (tiada +, tiada 0 depan selepas kod negara) sebelum hantar ke API, ikut contoh dalam dokumentasi ustazai.my.

Rate limiting: Hantar mesej dengan delay 2-5 saat antara setiap satu (loop dengan setTimeout atau batch kecil) supaya tak nampak macam spam kepada WhatsApp — ini penting untuk elak nombor kena flag/ban. Dokumentasi ustazai.my juga sarankan guna WhatsApp biasa (bukan WhatsApp Business) pada device untuk kestabilan lebih baik.

Setup Cron:

select cron.schedule(
  'send-whatsapp-followups',
  '0 * * * *', -- setiap jam
  $$
  select net.http_post(
    url := 'https://[project-ref].supabase.co/functions/v1/send-followups',
    headers := '{"Authorization": "Bearer [SERVICE_ROLE_KEY]"}'::jsonb
  );
  $$
);


4. Edge Function — Webhook Terima Reply (Jika ustazai.my Support)

Nota: Dokumentasi ustazai.my yang ada setakat ni hanya cover "Send Message API". Sebelum bina bahagian ni, sila semak dengan support ustazai.my sama ada mereka sediakan webhook untuk terima mesej masuk (incoming message). Kalau ada, teruskan logik di bawah. Kalau tiada, automation masih boleh jalan (hantar followup ikut jadual), cuma bahagian "auto-stop bila lead reply" perlu dibuat secara manual (staff tukar status lead dalam CRM bila nampak lead dah reply).

Kalau ustazai.my ada sediakan webhook, cipta Edge Function whatsapp-webhook:

Logik:

ustazai.my hantar payload bila ada mesej masuk (set webhook URL ini dalam dashboard ustazai.my, jika opsyen tersedia)

Cari lead berdasarkan no. telefon yang reply

Update leads.followup_status = 'replied'

Cancel semua lead_followups yang status = 'pending' untuk lead tersebut (set jadi cancelled)

(Optional) Log mesej reply dalam table lead_messages untuk rekod perbualan

Alternatif tanpa webhook: Tambah butang manual "Tandakan Sudah Reply" pada setiap lead dalam CRM — bila staff klik, sistem terus cancel semua pending followup untuk lead tersebut. Ni penting supaya lead yang dah respond tak terus terima mesej followup berikutnya.

Juga tambah logik: bila order lead tu berjaya "completed" dalam CRM sedia ada, auto-set followup_status = 'converted' dan cancel followup yang belum hantar (guna trigger pada table orders) — ini tak bergantung pada webhook, boleh terus dibina.

5. Admin UI — Integrasi dalam ACS Legacy CRM Sedia Ada

Reka bentuk mesti sepadan dengan tema light CRM sedia ada (sidebar navy gelap, kad statistik warna-warni bulat penjuru, kandungan utama putih/#F5F6FA, font Inter). Jangan guna dark theme #0C0E11 — itu untuk laman awam amancarseat.com sahaja, bukan untuk CRM ini.

A. Kemaskini Halaman "Lead Management" Sedia Ada

Tambah 1 stat card baharu pada baris kad statistik sedia ada (Lead Baru, Followup, Closed, Total Leads, Conversion Rate):

Kad "WhatsApp Terhantar Hari Ini" — warna hijau (#22C069), papar [jumlah sent] / [jumlah dijadualkan] untuk hari semasa, ikon ti-brand-whatsapp

Tambah 1 tab baharu sebelah tab sedia ada "Graf" dan "Senarai Lead":

Tab "WhatsApp Followup" — bila diklik, papar jadual di bawah

Jadual "Jadual Followup Aktif" (dalam tab WhatsApp Followup):

Toggle status "Automation: ON/OFF" dan butang "Uruskan Sequence" (pergi ke halaman Settings di bahagian B)

Kolum: Nama Lead, No. Telefon, Hari (contoh "Hari 7"), Status, Tarikh Dijadual, Menu aksi (⋯)

Badge warna status: Sent = hijau, Pending = kuning, Replied = ungu, Failed = merah

Klik menu aksi (⋯) bagi setiap row → opsyen "Hantar Sekarang" atau "Cancel Followup"

B. Halaman Baharu — "WhatsApp Automation Settings"

Boleh diakses dari sidebar (menu baharu) atau butang "Uruskan Sequence" dari Lead Management.

Panel 1 — Sambungan API (kad kiri):

Field "Endpoint" — read-only, papar https://ustazai.my/send-message

Field "API Key" — jenis password dengan butang show/hide (ikon mata)

Field "Sender (nombor device WhatsApp)" — boleh edit

Toggle "Automation Aktif" (global on/off)

Butang "Test Sambungan" — hantar satu mesej test untuk confirm API jalan sebelum live

Panel 2 — Ringkasan Sequence (kad kanan):

Nama sequence semasa + senarai chip hari (D0, D3, D7, D10, D14, D17, D21, D24, D27, D30)

Butang "Edit Mesej Setiap Hari" → scroll/pergi ke Panel 3

Panel 3 — Borang Mesej Harian (kad bawah, full width):

Tab pilihan hari (D0, D3, D7, D10, D14...) — klik satu tab, textarea di bawah papar/tukar kepada mesej hari tersebut

Textarea besar untuk edit message_template bagi hari yang dipilih

Nota placeholder tersedia: {{nama}}, {{produk}}

Butang "Simpan Mesej" — update message_template untuk step tersebut dalam table followup_steps

Butang "+ Tambah Hari Baharu" untuk extend sequence melebihi 10 hari sedia ada

Penting — sambungan API Key dengan backend: USTAZAI_API_KEY dan USTAZAI_SENDER_NUMBER yang dimasukkan dalam Panel 1 mesti disimpan dalam Supabase secrets (bukan terus dalam table biasa yang boleh dibaca client-side). UI cuma papar status "Connected"/"Not connected" dan medan password yang di-mask — nilai sebenar hanya diakses oleh Edge Function semasa hantar mesej.

Nota Penting untuk Lovable

Guna tema light CRM sedia ada (sidebar navy gelap, kad statistik bulat penjuru warna-warni, kandungan #F5F6FA/putih, font Inter) untuk semua UI baharu ni — jangan guna dark theme #0C0E11 (itu untuk laman awam amancarseat.com sahaja)

Pastikan RLS (Row Level Security) di-set betul pada semua table baru — hanya admin/staff boleh akses

Jangan expose USTAZAI_API_KEY pada client-side — semua API call ke ustazai.my kena jalan dari Edge Function (server-side) je

Test dengan sequence pendek dulu (2-3 step, day_offset 0 dan 1) sebelum guna sequence penuh 10x sebulan, untuk pastikan cron dan API call function betul

Format nombor telefon lead mesti konsisten 60xxxxxxxxx sebelum simpan dalam database, supaya senang hantar terus ke API tanpa perlu format semula setiap kali

This project was built with [Lovable](https://lovable.dev).

## Build with Lovable

Continue developing this project in the [Lovable editor](https://lovable.dev/projects/1f9c508c-d206-414c-b804-b524e59ee677).

- **Ship faster**: describe what you want to build and Lovable handles the code.
- **Stay in sync**: every change made in Lovable is committed straight to this repository.
- **Full ownership**: this code is yours. Push to `main` on GitHub and your changes sync back into Lovable, ready for your next prompt.

## Development

Prefer working locally? You need Node.js and npm — [install with nvm](https://github.com/nvm-sh/nvm#installing-and-updating).

```sh
git clone <this-repository-url>
cd <repository-name>
npm i
npm run dev
```
