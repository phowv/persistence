CREATE TABLE public.item_similarities (
    source_photo_id UUID NOT NULL,
    target_photo_id UUID NOT NULL,
    similarity_type VARCHAR(32) NOT NULL,
    model_version VARCHAR(128) NOT NULL,
    similarity REAL NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (
        source_photo_id,
        target_photo_id,
        similarity_type,
        model_version
    ),

    CHECK (source_photo_id <> target_photo_id),
    CHECK (similarity >= 0 AND similarity <= 1)
);

CREATE INDEX ix_item_similarities_lookup
ON public.item_similarities (
    similarity_type,
    model_version,
    source_photo_id,
    similarity DESC
);
