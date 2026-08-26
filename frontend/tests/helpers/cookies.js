const setCookies = (name, value) => {
	document.cookie = name + '=' + value + '; Path=/;';
};

const deleteCookies = (name) => {
	//set the expires date to delete a cookie
	document.cookie = name + '=; Path=/; Expires=Thu, 01 Jan 2000 00:00:01 GMT;';
};

export { setCookies, deleteCookies };
