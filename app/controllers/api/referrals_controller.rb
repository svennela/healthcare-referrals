class Api::ReferralsController < Api::BaseController
  def index
    referrals = Referral.recent.limit(INDEX_LIMIT)
    render json: { referrals: referrals.map { |referral| ReferralSerializer.new(referral).as_json } }
  end

  def show
    referral = Referral.find(params[:id])
    render json: { referral: ReferralSerializer.new(referral).as_json }
  end

  def create
    attributes = params.require(:referral).permit(:patient_id, :specialty, :notes)
    patient = Patient.find(attributes.require(:patient_id))
    result = Referrals::CreateReferral.call(
      patient: patient,
      specialty: attributes[:specialty],
      notes: attributes[:notes]
    )

    body = {
      referral: ReferralSerializer.new(result.referral).as_json,
      meta: { job_enqueued: result.enqueued }
    }

    if result.enqueued
      render json: body, status: :created
    else
      body[:error] = {
        code: "service_unavailable",
        message: "The referral was saved but could not be queued. It remains pending; run referrals:enqueue_open when Redis is available."
      }
      render json: body, status: :service_unavailable
    end
  end
end
