// Add codes, as required.
const HTTP_STATUS_CODES = {
	OK									: 200,
	Created							: 201,
	Accepted						: 202,
	NoContent						: 204,

	NotModified					: 304,

	BadRequest					: 400,
	Unauthorized				: 401,
	PaymentRequired 		: 402,
	Forbidden						: 403,
	NotFound						: 404,
	UnprocessableEntity	: 422,
	TooManyRequests			: 429,

	InternalServerError	: 500,
	BadGateway					: 502,
	ServiceUnavailable	: 503,
	GatewayTimeout			: 504
};


export { HTTP_STATUS_CODES};
