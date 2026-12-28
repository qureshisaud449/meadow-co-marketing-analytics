# Meadow & Co — Marketing Analytics

End-to-end marketing analytics project for **Meadow & Co**, a simulated 3-year-old London-based Direct-to-Consumer (DTC) skincare brand. Built as a lead-analyst engagement for the Head of Growth: clean messy, siloed data from 5 sources, reconcile reporting gaps, and turn raw numbers into a data-backed budget recommendation.

## Business Problem

Marketing spend has climbed significantly over 18 months (Jan 2025 – Jun 2026), but leadership lacks visibility into whether that spend is driving profitable growth or funding inefficient waste, across Google Search, Google Shopping, Meta Ads, Affiliate, Organic Search, Email, and Direct traffic.

## Business Questions Answered

1. **Channel ROI** — which channels drive profitable growth vs. buy empty conversions?
2. **Customer Segmentation** — which customer personas are most valuable, and does ad spend align with them?
3. **Funnel Leakage** — where do users drop off (Sessions → Cart → Checkout → Purchase), and how does this differ by device?
4. **A/B Test Validation** — did October's restock email subject-line variant win due to a real lift, or random noise?
5. **Budget Optimization** — how should next quarter's channel budget be reallocated?

## Tools & Skills

Excel (XLOOKUP, PivotTables) · SQL — MySQL and Google BigQuery (data cleaning, view-based data modeling, star schema design, UDFs) · Power BI (data modeling, DAX, 5-page interactive report) · Looker Studio (3-page dashboard) · Python (two-proportion z-test, embedded in Power BI) · Statistical hypothesis testing · Marketing analytics (ROAS, ROI, RFM segmentation, funnel analysis, budget allocation)

## Methodology

This project mirrors how a real analytics workflow scales with data volume, rather than jumping straight to the most advanced tool:

1. **Excel** — first-pass cleaning on the raw marketing spend data: `XLOOKUP` against a channel-mapping table to standardise inconsistent channel names (`Meta_Ads`, `meta ads`, `FB/IG Ads` → `Meta Ads`), currency-string parsing, duplicate-row detection via a composite key, and a PivotTable/PivotChart summary. See [`excel/channel_spend_cleaning.xlsx`](excel/channel_spend_cleaning.xlsx).
2. **SQL (MySQL)** — the same cleaning logic, rebuilt as a proper star-schema data model once the scale (5 source tables, 40,000+ funnel rows, multi-table joins) made Excel the wrong tool for the job.
3. **Power BI** — the cleaned SQL views modeled into a 5-page interactive report with 19 DAX measures.
4. **Python** — a two-proportion z-test embedded directly in Power BI to statistically validate the A/B test result, rather than relying on a raw percentage comparison.
5. **BigQuery + Looker Studio (Dec 2026)**: rebuilt the cleaning and analysis layer in Google BigQuery and published a 3-page Looker Studio dashboard. This surfaced a data-quality bug in the MySQL build (see below).

## Repository Structure
```
data/raw/     → Original uncleaned CSV files (before any cleaning)
excel/ → Initial data cleaning (XLOOKUP, duplicate detection, PivotTable/PivotChart)
sql/ → MySQL scripts: staging/cleaning, production views, analysis queries
powerbi/ → The Power BI report file (.pbix)
screenshots/ → Static images of all 5 report pages
docs/ → 1-page executive summary (recruiter-facing)
bigquery/     → BigQuery SQL: clean views, analysis queries, data-quality checks
```



## Key Findings

> **Correction (Dec 2026):** rebuilding the pipeline in BigQuery showed that 317 spend rows written with a "£" sign (£2,634, 13% of paid spend) had been silently converted to 0 in the original MySQL build. The figures below are the corrected ones. The Power BI screenshots further down still show the original figures.

**Channel ROI:** Blended paid ROAS is **1.21** (£24.65K paid-channel revenue on £20,321 paid spend). Affiliate is the standout performer (ROAS 4.27, £9 cost per order) despite the smallest budget. Meta Ads is below breakeven (ROAS 0.64, £64 cost per order) despite being the largest spend line, at about 61% of paid spend. Google Search 2.09 · Google Shopping 1.72.

**Customer Segmentation:** (keep your existing paragraph as it is)

**Funnel Leakage:** (keep as it is)

**A/B Test Validation:** (keep as it is)

**Budget Optimization:** Shift budget from Meta Ads toward Affiliate, Google Search and Google Shopping, keeping the same total, while protecting the Meta spend that reaches the high-value Anti-Ageing persona. The corrected spend data strengthens this case, because Meta's gap to breakeven is wider than first reported.

**Budget Optimization:** Recommended reallocating ~£2,615 from Meta Ads into Google Shopping, Google Search, and Affiliate — same total budget, shifted toward channels already proving they convert spend into profit.

## BigQuery + Looker Studio rebuild (Dec 2026)

I rebuilt the cleaning and analysis layer in **Google BigQuery** (`bigquery/` folder) and published a **3-page Looker Studio dashboard** (Channel ROI, Funnel by device, RFM segments): [View dashboard](https://datastudio.google.com/reporting/9b6c5d41-5376-4255-97e6-2ebb00d620d2)

**How the bug was caught:** `03_data_quality.sql` splits spend by whether the value contains "£". In MySQL, casting "£12.50" to a number silently returned 0. The BigQuery version uses `SAFE_CAST`, which returns NULL rather than 0, so a bad value stays visible instead of quietly shrinking spend.

**Impact:** the conclusions held (Affiliate strongest, Meta Ads below breakeven), but paid spend was understated by 13%, which made every channel's ROAS look better than it was.

## Report Pages

### 1. Channel ROI
![Channel ROI](screenshots/01_channel_roi.png)

### 2. Customer Segmentation
![Customer Segmentation](screenshots/02_customer_segmentation.png)

### 3. Funnel Leakage
![Funnel Leakage](screenshots/03_funnel_leakage.png)

### 4. A/B Test Validation
![A/B Test Validation](screenshots/04_ab_test_validation.png)

### 5. Budget Optimization
![Budget Optimization](screenshots/05_budget_optimization.png)

## Executive Summary

A 1-page, recruiter-facing summary of the business problem, approach, and recommendations is available in [`docs/executive_summary.docx`](docs/executive_summary.docx).

## Author

**Saud Qureshi** — MSc Digital Marketing
[LinkedIn](https://www.linkedin.com/in/saudqureshi2711/) · [Portfolio](https://www.saudqureshi.com/)
