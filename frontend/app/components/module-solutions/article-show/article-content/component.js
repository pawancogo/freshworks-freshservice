import Component from "@glimmer/component";

export default class ArticleContentComponent extends Component {

	get article() {
		return this.args.article;
	}

	get attachments() {
		return this.article.attachments;
	}

	get cloudFiles() {
		return this.article.cloudFiles;
	}

	get canShowAttachments() {
		return this.article.attachments?.length || this.article.cloudFiles?.length;
	}
}
