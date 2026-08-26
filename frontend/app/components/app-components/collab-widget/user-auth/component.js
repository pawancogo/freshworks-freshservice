import Component from '@glimmer/component';


export default class MsTeamsSlider extends Component {
	get installLink() {
		const paramString = window.location.search?.slice(1);
		const searchParams = new URLSearchParams(paramString);
		searchParams.delete('error_code');
		searchParams.delete('error');
		const redirectUrl = `${window.location.origin}${window.location.pathname}?${searchParams}`;
		return `${this.args.installLink}&redirect_url=${redirectUrl}`;
	}
}
