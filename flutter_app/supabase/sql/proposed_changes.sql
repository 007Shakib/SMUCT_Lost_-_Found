-- Allow 'pending' and 'pending_claim' status in items table check constraint for moderation and claims
ALTER TABLE public.items DROP CONSTRAINT IF EXISTS items_status_check;
ALTER TABLE public.items ADD CONSTRAINT items_status_check CHECK (status IN ('active', 'pending', 'pending_claim', 'resolved', 'removed'));
