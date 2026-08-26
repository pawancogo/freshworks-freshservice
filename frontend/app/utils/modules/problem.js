import { A } from '@ember/array';

const getProblemSolutionsByType = (articleType, modelArticles) => {
	return A(modelArticles).filterBy('articleType', articleType);
}

export {
    getProblemSolutionsByType
}
