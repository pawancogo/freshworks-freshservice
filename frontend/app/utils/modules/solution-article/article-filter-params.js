/**
 * Derives the status/review-date filter state from raw route params.
 * Used by all article-listing routes to avoid repeating the same four lines.
 *
 * @param {object} params - raw route params (or query params)
 * @returns {{ statusFromUrl: string, hasExplicitStatus: boolean, hasReviewDateFilter: boolean, filterApplied: boolean }}
 */
export function resolveStatusFilter(params) {
	const statusFromUrl = String(params.status || '').trim();
	const hasExplicitStatus = Boolean(statusFromUrl);
	const hasReviewDateFilter = Boolean(params.review_status);
	const filterApplied = hasExplicitStatus || hasReviewDateFilter;
	return { statusFromUrl, hasExplicitStatus, hasReviewDateFilter, filterApplied };
}

/**
 * Writes the shared status/review_status keys into `serializedParams`.
 * Suitable for category and folder routes where status is passed through as-is
 *
 * @param {object} serializedParams - the params object being built
 * @param {object} params - raw route params
 */
export function applyStatusFilterParams(serializedParams, params) {
	const { statusFromUrl, hasExplicitStatus, hasReviewDateFilter, filterApplied } = resolveStatusFilter(params);

	if (filterApplied) {
		serializedParams['status_filter'] = true;
	}

	if (hasExplicitStatus) {
		serializedParams['status'] = statusFromUrl;
	}

	if (hasReviewDateFilter) {
		serializedParams['review_status'] = params.review_status;
	}
}
