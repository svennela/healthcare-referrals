module JsonResponse
  def json_body
    response.parsed_body
  end
end
