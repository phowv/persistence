CREATE TABLE public.item_embeddings (
    photo_id UUID NOT NULL REFERENCES public.items(photo_id) ON DELETE CASCADE,
    encoder_version TEXT NOT NULL,
    image_embedding VECTOR(512) NOT NULL,
    image_hash TEXT NOT NULL,
    object_etag TEXT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (photo_id, encoder_version)
);
