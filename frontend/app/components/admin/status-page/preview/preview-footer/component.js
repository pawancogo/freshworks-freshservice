import Component from "@glimmer/component";

import { SOCIAL_LINKS } from "freshservice/constants/admin/status-page/customization/page-information";

export default class AdminStatusPagePreviewFooterComponent extends Component {
	get iconLinks() {
		const iconLinks = [
			{
				url: this.args.homeUrl ? 'home' : '',
				label: 'home'
			},
			{
				url: this.args.showRss ? 'rss' : '',
				label: 'rss'
			},
			...this.args.socialLinks.serialize()
		];
		return iconLinks
			.reduce((acc, link) => {
				if(link.label && link.url?.trim()) {
					const socialLinkInfo = SOCIAL_LINKS.find((item) => item.value === link.label);
					acc.push({
						url: link.url,
						icon: socialLinkInfo.icon,
						label: socialLinkInfo.label
					});
				}
				return acc;
			}, []);
	}
}
