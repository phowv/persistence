CREATE TABLE IF NOT EXISTS public.artifact_snapshots (
    snapshot_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    artifact_type   TEXT NOT NULL,
    model_version   TEXT NOT NULL,
    valid_from      TIMESTAMPTZ NOT NULL,
    valid_to        TIMESTAMPTZ,
    data_cutoff     TIMESTAMPTZ,
    parameters      JSONB NOT NULL DEFAULT '{}'::jsonb,
    row_count       INTEGER,
    built_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT artifact_snapshots_validity_check
        CHECK (valid_to IS NULL OR valid_to > valid_from)
);

CREATE UNIQUE INDEX IF NOT EXISTS artifact_snapshots_identity_uq
    ON public.artifact_snapshots (artifact_type, model_version, valid_from);

CREATE UNIQUE INDEX IF NOT EXISTS artifact_snapshots_single_open_uq
    ON public.artifact_snapshots (artifact_type, model_version)
    WHERE valid_to IS NULL;

CREATE INDEX IF NOT EXISTS artifact_snapshots_as_of_idx
    ON public.artifact_snapshots (artifact_type, model_version, valid_from DESC, valid_to);

CREATE TABLE IF NOT EXISTS public.items_history (
    photo_id        UUID NOT NULL,
    owner_id        UUID,
    title           TEXT NOT NULL,
    description     TEXT NOT NULL,
    tags            TEXT[] NOT NULL,
    bucket_name     TEXT,
    object_key      TEXT,
    text_hash       TEXT,
    image_hash      TEXT,
    likes_count     INTEGER NOT NULL DEFAULT 0,
    is_available    BOOLEAN NOT NULL,
    created_at      TIMESTAMPTZ,
    updated_at      TIMESTAMPTZ,
    took_at         TIMESTAMPTZ,
    synced_at       TIMESTAMPTZ NOT NULL,
    valid_from      TIMESTAMPTZ NOT NULL,
    valid_to        TIMESTAMPTZ,
    recorded_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (photo_id, valid_from),
    CONSTRAINT items_history_validity_check
        CHECK (valid_to IS NULL OR valid_to > valid_from)
);

CREATE INDEX IF NOT EXISTS items_history_as_of_idx
    ON public.items_history (valid_from, valid_to)
    WHERE is_available;

CREATE INDEX IF NOT EXISTS items_history_photo_valid_idx
    ON public.items_history (photo_id, valid_from DESC, valid_to);

INSERT INTO public.items_history (
    photo_id, owner_id, title, description, tags, bucket_name, object_key,
    text_hash, image_hash, likes_count, is_available, created_at, updated_at,
    took_at, synced_at, valid_from, valid_to
)
SELECT
    i.photo_id, i.owner_id, i.title, i.description, i.tags, i.bucket_name,
    i.object_key, i.text_hash, i.image_hash, COALESCE(i.likes_count, 0),
    i.is_available, i.created_at, i.updated_at, i.took_at,
    COALESCE(i.synced_at, NOW()),
    NOW(),
    NULL
FROM public.items i
ON CONFLICT (photo_id, valid_from) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.users_history (
    user_id         UUID NOT NULL,
    created_at      TIMESTAMPTZ,
    is_active       BOOLEAN NOT NULL,
    synced_at       TIMESTAMPTZ NOT NULL,
    valid_from      TIMESTAMPTZ NOT NULL,
    valid_to        TIMESTAMPTZ,
    recorded_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, valid_from),
    CONSTRAINT users_history_validity_check
        CHECK (valid_to IS NULL OR valid_to > valid_from)
);

CREATE INDEX IF NOT EXISTS users_history_photo_valid_idx
    ON public.users_history (user_id, valid_from DESC, valid_to);

CREATE INDEX IF NOT EXISTS users_history_as_of_idx
    ON public.users_history (valid_from, valid_to)
    WHERE is_active;

INSERT INTO public.users_history (
    user_id, created_at, is_active, synced_at, valid_from, valid_to
)
SELECT
    u.user_id, u.created_at, u.is_active,
    COALESCE(u.synced_at, NOW()),
    NOW(),
    NULL
FROM public.users u
ON CONFLICT (user_id, valid_from) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.item_embeddings_history (
    embedding_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    snapshot_id         BIGINT REFERENCES public.artifact_snapshots (snapshot_id),
    photo_id            UUID NOT NULL,
    encoder_version     TEXT NOT NULL,
    image_embedding     vector NOT NULL,
    image_hash          TEXT NOT NULL,
    object_etag         TEXT,
    source_valid_from   TIMESTAMPTZ,
    valid_from          TIMESTAMPTZ NOT NULL,
    valid_to            TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT item_embeddings_history_validity_check
        CHECK (valid_to IS NULL OR valid_to > valid_from)
);

CREATE INDEX IF NOT EXISTS item_embeddings_history_as_of_idx
    ON public.item_embeddings_history (photo_id, encoder_version, valid_from DESC, valid_to);

CREATE INDEX IF NOT EXISTS item_embeddings_history_snapshot_idx
    ON public.item_embeddings_history (snapshot_id);

CREATE INDEX IF NOT EXISTS item_embeddings_history_version_idx
    ON public.item_embeddings_history (encoder_version, valid_from, valid_to);

INSERT INTO public.artifact_snapshots (
    artifact_type, model_version, valid_from, valid_to, data_cutoff,
    parameters, row_count, built_at
)
SELECT
    'item_embeddings',
    e.encoder_version,
    NOW(),
    NULL,
    NULL,
    '{"backfill": true}'::jsonb,
    COUNT(*),
    NOW()
FROM public.item_embeddings e
GROUP BY e.encoder_version
ON CONFLICT (artifact_type, model_version) WHERE valid_to IS NULL DO NOTHING;

INSERT INTO public.item_embeddings_history (
    snapshot_id, photo_id, encoder_version, image_embedding,
    image_hash, object_etag, source_valid_from, valid_from, valid_to, created_at
)
SELECT
    s.snapshot_id,
    e.photo_id,
    e.encoder_version,
    e.image_embedding,
    e.image_hash,
    e.object_etag,
    ih.valid_from,
    s.valid_from,
    NULL,
    COALESCE(e.updated_at, NOW())
FROM public.item_embeddings e
JOIN public.artifact_snapshots s
    ON s.artifact_type = 'item_embeddings'
   AND s.model_version = e.encoder_version
   AND s.valid_to IS NULL
LEFT JOIN LATERAL (
    SELECT h.valid_from
    FROM public.items_history h
    WHERE h.photo_id = e.photo_id
      AND h.valid_from <= s.valid_from
      AND (h.valid_to IS NULL OR h.valid_to > s.valid_from)
    ORDER BY h.valid_from DESC
    LIMIT 1
) ih ON TRUE;

CREATE TABLE IF NOT EXISTS public.item_similarities_history (
    similarity_id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    snapshot_id         BIGINT REFERENCES public.artifact_snapshots (snapshot_id),
    source_photo_id     UUID NOT NULL,
    target_photo_id     UUID NOT NULL,
    similarity_type     TEXT NOT NULL
                        CHECK (similarity_type IN ('visual', 'collaborative')),
    model_version       TEXT NOT NULL,
    similarity          DOUBLE PRECISION NOT NULL,
    valid_from          TIMESTAMPTZ NOT NULL,
    valid_to            TIMESTAMPTZ,
    built_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT item_similarities_history_validity_check
        CHECK (valid_to IS NULL OR valid_to > valid_from),
    CONSTRAINT item_similarities_history_no_self_check
        CHECK (source_photo_id <> target_photo_id)
);

CREATE INDEX IF NOT EXISTS item_similarities_history_lookup_idx
    ON public.item_similarities_history
       (source_photo_id, similarity_type, model_version, valid_from DESC, valid_to);

CREATE INDEX IF NOT EXISTS item_similarities_history_snapshot_idx
    ON public.item_similarities_history (snapshot_id);

CREATE INDEX IF NOT EXISTS item_similarities_history_as_of_idx
    ON public.item_similarities_history (similarity_type, model_version, valid_from, valid_to);

INSERT INTO public.artifact_snapshots (
    artifact_type, model_version, valid_from, valid_to, data_cutoff,
    parameters, row_count, built_at
)
SELECT
    CASE sim.similarity_type
        WHEN 'visual' THEN 'visual_similarities'
        ELSE 'collaborative_similarities'
    END,
    sim.model_version,
    NOW(),
    NULL,
    NULL,
    '{"backfill": true}'::jsonb,
    COUNT(*),
    NOW()
FROM public.item_similarities sim
WHERE sim.similarity_type IN ('visual', 'collaborative')
GROUP BY sim.similarity_type, sim.model_version
ON CONFLICT (artifact_type, model_version) WHERE valid_to IS NULL DO NOTHING;

INSERT INTO public.item_similarities_history (
    snapshot_id, source_photo_id, target_photo_id, similarity_type,
    model_version, similarity, valid_from, valid_to, built_at
)
SELECT
    s.snapshot_id,
    sim.source_photo_id,
    sim.target_photo_id,
    sim.similarity_type,
    sim.model_version,
    sim.similarity,
    s.valid_from,
    NULL,
    COALESCE(sim.created_at, NOW())
FROM public.item_similarities sim
JOIN public.artifact_snapshots s
    ON s.model_version = sim.model_version
   AND s.valid_to IS NULL
   AND s.artifact_type = CASE sim.similarity_type
       WHEN 'visual' THEN 'visual_similarities'
       ELSE 'collaborative_similarities'
   END
WHERE sim.similarity_type IN ('visual', 'collaborative')
  AND sim.source_photo_id <> sim.target_photo_id;
