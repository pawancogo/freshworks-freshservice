let poUtil = {
	addAddressDetails: function (address) {
		let result = '';
		Object.keys(address).forEach(item => {
			if (address[item])
				result = result + address[item] + '\n'
		})
		return result.slice(0,-1);
	},
	//Making this change to incorporate Vendor Requester Decouple
	addContactDetails: function (entity, result, userDecoupled) {
		let name = userDecoupled ? entity.contactName : entity.name;
		let email = userDecoupled ? entity.email : entity.primaryEmail;
		let phone = userDecoupled ? entity.phone : entity.workPhoneNumber;
		let mobile = entity.mobile;
		if (name) {
			result = name + '\n' + result;
		}
		if (email) {
			result = result + '\n' + email;
		}
		if (phone) {
			result = result + '\n' + phone;
		}
		if (mobile) {
			result = result + '\n' + mobile;
		}

		return result
	},
	parseValue: function (value) {
		if (value === undefined || value === null || value === '') {
			return 0;
		} else {
			return parseFloat(value);
		}
	},
	roundFloat: function (num, places) {
		places = places > 0 ? places : 1;
		let divisor = Math.pow(10, parseInt(places));
		return Math.round((num + Number.EPSILON) * divisor) / divisor
	}
}
export default poUtil;
