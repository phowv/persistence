CREATE INDEX IF NOT EXISTS idx_item_embeddings_image_hnsw
ON public.item_embeddings USING hnsw (image_embedding vector_cosine_ops);

CREATE INDEX IF NOT EXISTS idx_interactions_recs_user
ON public.interactions (user_id, occurred_at DESC, photo_id);

CREATE INDEX IF NOT EXISTS idx_interactions_recs_popular
ON public.interactions (occurred_at DESC, photo_id)
WHERE event_type IN ('photo_click', 'photo_original_open');
