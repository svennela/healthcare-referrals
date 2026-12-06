class Api::PatientsController < Api::BaseController
  def index
    patients = Patient.recent.limit(INDEX_LIMIT)
    render json: { patients: patients.map { |patient| PatientSerializer.new(patient).as_json } }
  end

  def create
    patient = Patient.create!(patient_params)
    render json: { patient: PatientSerializer.new(patient).as_json }, status: :created
  end

  private

  def patient_params
    params.require(:patient).permit(:first_name, :last_name, :date_of_birth, :external_id)
  end
end
