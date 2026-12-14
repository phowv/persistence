CREATE TABLE public.events (
    event_id UUID PRIMARY KEY,
    event_type TEXT NOT NULL,
    session_id UUID NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL,
    received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    schema_version INTEGER NOT NULL CHECK (schema_version > 0),
    payload JSONB NOT NULL
);

CREATE INDEX idx_events_type_occurred_at
    ON public.events (event_type, occurred_at DESC);

CREATE INDEX idx_events_received_at
    ON public.events (received_at, event_id);
