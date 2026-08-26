import InfinityService from "ember-infinity/services/infinity";

/**
 * @module ember-infinity
 * @submodule services/infinity
 * @description
 * 	- This service overrides the existing infinity service from the addon
 * 	- This is used to load the data in a bi-directional way. (both when scrolling up and down)
 *
 * @customInfinityModalParam isBirectional
 *
 * @method infinityLoad
 * @param {object} infinityModel: the model to be loaded
 * @param {number} increment: the increment value to be used for loading the data
 *
 * @returns {object} the model to be loaded
 *
 */

export default class InfinityBiDirectionalService extends InfinityService {
	infinityLoad(infinityModel, increment = 1) {

		if (!infinityModel.isBirectional) {
			return super.infinityLoad(infinityModel, increment);
		}

		const isLoadingPrevPage = increment === -1;

		infinityModel.currentPage = isLoadingPrevPage ? infinityModel.leastKnownPage : infinityModel.lastKnownPage;

		const newLastKnownPage = Math.max(infinityModel.lastKnownPage, infinityModel.currentPage + 1);
		const newLeastKnownPage = Math.min(infinityModel.leastKnownPage, infinityModel.currentPage - 1);

		if (isLoadingPrevPage) {
			infinityModel.leastKnownPage = Math.max(newLeastKnownPage, 1);
			infinityModel.canLoadPrevPage = infinityModel.leastKnownPage !== 1;
		} else {
			infinityModel.lastKnownPage = Math.min(newLastKnownPage, infinityModel._totalPages);
		}

		return super.infinityLoad(infinityModel, increment);
	}
}
