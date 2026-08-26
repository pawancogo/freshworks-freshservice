import { SERVICE_HEALTH_STATUS } from 'freshservice/constants/services/common';

export default Object.keys(SERVICE_HEALTH_STATUS)
	.sort((a, b) => Number(a) - Number(b))
	.map((rankStr, index) => {
		const rank = Number(rankStr);
		const { name, label } = SERVICE_HEALTH_STATUS[rankStr];
		return {
			id: index + 1,
			name,
			label,
			rank,
		};
	});
