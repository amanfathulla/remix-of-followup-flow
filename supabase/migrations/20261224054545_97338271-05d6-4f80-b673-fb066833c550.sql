DROP POLICY IF EXISTS "allow anon delete reviews" ON public.reviews;
DROP POLICY IF EXISTS "allow anon update reviews" ON public.reviews;
DROP POLICY IF EXISTS "Allow all users to view reviews" ON public.reviews;
DROP POLICY IF EXISTS "Public can read reviews" ON public.reviews;
DROP POLICY IF EXISTS "Users can view all reviews" ON public.reviews;
DROP POLICY IF EXISTS "Public can insert reviews" ON public.reviews;

REVOKE UPDATE, DELETE ON public.reviews FROM anon;
GRANT SELECT, INSERT ON public.reviews TO anon;

CREATE POLICY "Public can read anonymous reviews"
ON public.reviews
FOR SELECT
TO anon, authenticated
USING (user_id IS NULL);

CREATE POLICY "Public can submit anonymous reviews"
ON public.reviews
FOR INSERT
TO anon
WITH CHECK (user_id IS NULL);

CREATE POLICY "Users can view own reviews"
ON public.reviews
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

CREATE POLICY "Admins can view all reviews"
ON public.reviews
FOR SELECT
TO authenticated
USING (public.has_role(auth.uid(), 'admin'::app_role));