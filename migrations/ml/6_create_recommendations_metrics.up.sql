CREATE TABLE public.recommendation_metric_runs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    run_name VARCHAR(128),
    model_name VARCHAR(128) NOT NULL,
    model_version VARCHAR(128),

    status VARCHAR(32) NOT NULL DEFAULT 'running',

    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    finished_at TIMESTAMPTZ,

    evaluation_period_start TIMESTAMPTZ,
    evaluation_period_end TIMESTAMPTZ,

    dataset_size BIGINT,
    evaluated_users BIGINT,
    evaluated_items BIGINT,

    duration_ms BIGINT,

    metrics JSONB NOT NULL DEFAULT '{}'::jsonb,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    parameters JSONB NOT NULL DEFAULT '{}'::jsonb,
    extra_data JSONB NOT NULL DEFAULT '{}'::jsonb,

    error_message TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT recommendation_metric_runs_status_check
        CHECK (status IN ('running', 'completed', 'failed')),

    CONSTRAINT recommendation_metric_runs_period_check
        CHECK (
            evaluation_period_start IS NULL
            OR evaluation_period_end IS NULL
            OR evaluation_period_start <= evaluation_period_end
        ),

    CONSTRAINT recommendation_metric_runs_duration_check
        CHECK (duration_ms IS NULL OR duration_ms >= 0),

    CONSTRAINT recommendation_metric_runs_dataset_size_check
        CHECK (dataset_size IS NULL OR dataset_size >= 0),

    CONSTRAINT recommendation_metric_runs_users_check
        CHECK (evaluated_users IS NULL OR evaluated_users >= 0),

    CONSTRAINT recommendation_metric_runs_items_check
        CHECK (evaluated_items IS NULL OR evaluated_items >= 0)
);

CREATE INDEX idx_recommendation_metric_runs_model
    ON public.recommendation_metric_runs (model_name, model_version);

CREATE INDEX idx_recommendation_metric_runs_created_at
    ON public.recommendation_metric_runs (created_at DESC);

CREATE INDEX idx_recommendation_metric_runs_status
    ON public.recommendation_metric_runs (status);

CREATE INDEX idx_recommendation_metric_runs_metrics
    ON public.recommendation_metric_runs USING GIN (metrics);

CREATE INDEX idx_recommendation_metric_runs_metadata
    ON public.recommendation_metric_runs USING GIN (metadata);
