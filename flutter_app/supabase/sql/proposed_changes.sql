-- Allow 'pending' status in items table check constraint for admin moderation
ALTER TABLE public.items DROP CONSTRAINT IF EXISTS items_status_check;
ALTER TABLE public.items ADD CONSTRAINT items_status_check CHECK (status IN ('active', 'pending', 'resolved', 'removed'));
