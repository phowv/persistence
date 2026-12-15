CREATE TABLE public.users (
    user_id UUID PRIMARY KEY,
    created_at TIMESTAMPTZ NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    synced_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.items (
    photo_id UUID PRIMARY KEY,
    owner_id UUID NOT NULL REFERENCES public.users(user_id),
    title TEXT NOT NULL DEFAULT '',
    description TEXT NOT NULL DEFAULT '',
    tags TEXT[] NOT NULL DEFAULT '{}',
    bucket_name TEXT NOT NULL,
    object_key TEXT NOT NULL,
    image_hash TEXT,
    text_hash TEXT NOT NULL,
    likes_count BIGINT NOT NULL DEFAULT 0 CHECK (likes_count >= 0),
    is_available BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    took_at TIMESTAMPTZ,
    synced_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.interactions (
    event_id UUID PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES public.users(user_id),
    photo_id UUID NOT NULL REFERENCES public.items(photo_id),
    session_id UUID NOT NULL,
    event_type TEXT NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL,
    received_at TIMESTAMPTZ NOT NULL,
    schema_version INTEGER NOT NULL CHECK (schema_version > 0),
    source TEXT,
    position INTEGER CHECK (position >= 0),
    impression_id UUID,
    view_id UUID,
    duration_ms BIGINT CHECK (duration_ms >= 0)
);

CREATE TABLE public.pipeline_state (
    pipeline_name TEXT PRIMARY KEY,
    cursor JSONB NOT NULL DEFAULT '{}',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_items_owner_id
    ON public.items (owner_id);

CREATE INDEX idx_items_updated_at
    ON public.items (updated_at, photo_id);

CREATE INDEX idx_items_available_created_at
    ON public.items (created_at DESC)
    WHERE is_available = TRUE;

CREATE INDEX idx_interactions_user_photo
    ON public.interactions (user_id, photo_id);

CREATE INDEX idx_interactions_user_occurred_at
    ON public.interactions (user_id, occurred_at DESC);

CREATE INDEX idx_interactions_photo_occurred_at
    ON public.interactions (photo_id, occurred_at DESC);

CREATE INDEX idx_interactions_occurred_at
    ON public.interactions (occurred_at);
