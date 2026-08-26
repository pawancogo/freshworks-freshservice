import JourneyBaseAdapter from './journey-base';

export default class JourneyRequestFormFieldAdapter extends JourneyBaseAdapter {
    pathForType = () => {
        return "requests/filter_fields"
    }
}