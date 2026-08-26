import { MEETINGS_LIMIT } from 'freshservice/constants/app-components/collab-widget/zoom';
import Response from 'ember-cli-mirage/response';
import { getPaginatedData } from '../helpers/paginate';
import { MOCK_ZOOM_COMMUNICATION_DETAILS } from 'freshservice/mirage/constants/communication-import';

export default function zoomCollaborationRoutes(server) {
	server.get('/api/_/tickets/:id/communications', function (schema, request) {
		let { per_page = MEETINGS_LIMIT['meetings_limit_exceeded'], page = 1 } =
			request.queryParams;
		if (server.networkError) {
			return new Response(500, {}, {});
		}
		if (server.emptyZoomCommunications) {
			return { communications: [], meta: { total_items: 0 } };
		}
		let communications = schema.communications.all();
		const { meta } = getPaginatedData(communications.models, per_page, page);
		return {
			communications: this.serialize(communications)?.communications,
			meta: {
				total_items: meta?.total_count,
			},
		};
	});

	server.delete(
		'/api/_/tickets/:ticketId/communications/:id',
		(schema, request) => {
			let id = request?.params?.id;
			schema.communications?.find(id).destroy();
			return new Response(204);
		}
	);

	server.post('/api/_/tickets/:id/communications', function (schema, request) {
		const zoomChannelType = 'zoom';
		const { channels } = JSON.parse(request.requestBody);
		const allCommunications = schema.communications.all() || [];
		let communicationTraitType = '';
		if (channels[0]?.channel_type === zoomChannelType) {
			const zoomCommunications = allCommunications.filter((comm) =>
				comm.communicationChannels.models?.some(
					(channel) => channel.channelType === zoomChannelType
				)
			);
			const totalZoomMeetings = zoomCommunications.length;
			if (totalZoomMeetings >= MEETINGS_LIMIT['meetings_limit_exceeded']) {
				return new Response(
					400,
					{},
					{ errors: [{ code: 'meetings_limit_exceeded' }] }
				);
			}
			const liveZoomMeetingsCount = zoomCommunications.filter((comm) => {
				const channel = comm.communicationChannels.models?.[0];
				const isLive = channel?.metaInfo?.status === 'started';
				return isLive;
			}).length;
			if (
				liveZoomMeetingsCount >= MEETINGS_LIMIT['live_meetings_limit_exceeded']
			) {
				return new Response(
					400,
					{},
					{ errors: [{ code: 'live_meetings_limit_exceeded' }] }
				);
			}
			communicationTraitType = 'withZoom';
		}
		const newCommunication = server.create(
			'communication',
			communicationTraitType
		);
		return newCommunication;
	});

	server.get(
		'/api/_/tickets/:ticketId/communications/zoom/:id/attachments',
		(schema, request) => {
			if (request.queryParams.type === 'transcript') {
				return MOCK_ZOOM_COMMUNICATION_DETAILS;
			}
		}
	);
}
