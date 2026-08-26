# Need this QueryHandler defined under SearchService namespace. This is being used by 'freshquery' gem.
module SearchService
  class QueryHandler < Search::V2::QueryHandler
  end
end
