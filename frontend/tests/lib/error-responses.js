const header = { "Content-Type": "application/json" };

/**
 * New errors to be updated here 
 */
const errors = {
	401: { status: "401", title: "You are not authorised"},
	404: { status: "404", title: "The resource was not found" },
	500: { status: "500", title: "The backend responded with an error" },
};

let errorResponses = {
	/**
 		* 404: { 
 		* 	code: 404, 
 		* 	header: { "Content-Type": "application/json" }, 
 		* 	errors: [{ status: "404", title: "Resource not found" }]
		* }, ...
	 */
};
Object.keys(errors).forEach(function (code) {
	errorResponses[code] = { code, header, errors: [errors[code]] };
});

export default errorResponses;