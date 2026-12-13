---
name: ai-quant-ml
description: Leakage-safe machine learning for Forex/CFD research and MT5 deployment, including feature engineering, validation, calibration and monitoring.
---

# AI Quant & Machine Learning

## Objective

Use ML only when it improves a defined baseline on unseen data after costs and operational constraints.

## Model lifecycle

1. Define target and prediction horizon.
2. Build point-in-time features available at decision time.
3. Split chronologically; use purging/embargo where labels overlap.
4. Fit preprocessing only on training data.
5. Train a simple baseline before complex models.
6. Tune within training/validation only.
7. Calibrate probabilities and evaluate decision thresholds.
8. Evaluate untouched out-of-sample and walk-forward.
9. Freeze feature schema, model version and inference contract.
10. Monitor drift, calibration, latency, missing features and model failures.

## Leakage controls

- No future OHLC values or unconfirmed swing points.
- No normalization/scaling fit on full dataset.
- No random split of sequential market observations.
- Align higher-timeframe features to the last fully closed higher-timeframe bar.
- Respect publication timestamps for macro/news/fundamental data.
- Avoid labels whose outcome window overlaps train/test boundaries without purging.
- Keep feature engineering and execution costs consistent between research and deployment.

## Model selection

- Start with logistic regression / simple tree baseline.
- Use LightGBM or XGBoost only when sample size, feature quality and validation support them.
- Avoid stacking multiple boosted trees merely because more models seem sophisticated.
- Compare models on net expectancy, calibration, stability, inference cost and failure modes.
- Feature importance is not causal evidence.
- Do not treat SHAP or feature importance as proof of an institutional mechanism.

## MT5 deployment options

Choose one explicitly:
- **Offline model → ONNX → MQL5 inference:** reduces runtime service dependency; verify supported operators and numerical parity.
- **Python service / bridge:** flexible but adds process, network, latency, memory and failure dependencies.
- **Rule-only fallback:** deterministic safe behavior when model unavailable.

Define:
- feature names/order/dtypes/normalization;
- model version/hash;
- inference timeout and failure policy;
- probability threshold;
- stale-data behavior;
- fallback behavior;
- retraining cadence and rollback.

The EA must never open a trade because an inference result is missing, stale, NaN or malformed. Do not let model output bypass RiskEngine.

## Evaluation

Report:
- ROC-AUC/PR-AUC only where relevant to class imbalance;
- calibration (Brier score/reliability curve);
- precision/recall at the actual operating threshold;
- net trading expectancy after costs;
- turnover/trade frequency;
- performance by regime/time block;
- model-vs-rule baseline;
- feature and prediction drift;
- inference latency and failure rate.

A model with better classification accuracy can still produce worse trading returns. Trading utility is the primary deployment criterion.
