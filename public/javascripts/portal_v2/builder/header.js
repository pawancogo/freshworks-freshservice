function getCompanyName(){
	var companyName = document.getElementsByClassName('portal-name')[0];
	return {
		value: (companyName && companyName.innerText) ||  PORTAL.name,
		style: getDisplayValue(companyName)
	}
}

function getCompanyLogo(){
	var companyLogo = document.getElementsByClassName('portal-logo')[0];
	var linkBackUrl = document.getElementsByClassName('linkback-url')[0];
	return {
		url: (companyLogo && companyLogo.src ) || PORTAL.logo,
		linkback_url: (linkBackUrl && linkBackUrl.getAttribute('href')) || PORTAL.linkback_url,
		style: getDisplayValue(companyLogo)
	}
}

function getPhoneNumber(){
	var phoneNumber = document.getElementsByClassName('helpdesk-number')[0];
	return {
		value: (phoneNumber && phoneNumber.innerText),
		style: getDisplayValue(phoneNumber),
		icon: phoneNumber && phoneNumber.classList.contains('ficon-phone')
	}
}

function getDisplayValue(element){
	return {
		display: (element && getComputedStyle(element).display) || 'none'
	}
}