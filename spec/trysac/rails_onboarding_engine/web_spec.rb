# frozen_string_literal: true

require "spec_helper"
require "support/host_app"

RSpec.describe Trysac::RailsOnboardingEngine::Web do
  let(:records) { Trysac::RailsOnboardingEngine::Record }
  let(:visitor) { browser }
  let(:settings) { described_class.config.onboarding }

  let(:tokens) { {} }

  before { records.delete_all }

  after { settings.merge!(on_complete: nil, finish_path: nil) }

  def browser
    ActionDispatch::Integration::Session.new(HostApp)
  end

  # Posts a form with the CSRF token of the page, as a browser does.
  def post(session, path, params, headers: {})
    tokens[session] ||= session.get("/start", headers: headers) &&
                        CGI.unescapeHTML(session.response.body[/name="csrf-token" content="([^"]+)"/, 1])
    session.post(path, params: params.merge(authenticity_token: tokens[session]), headers: headers)
  end

  def answer(session, step, answers, headers: {})
    post(session, "/start", { step: step, answers: answers }, headers: headers)
    session.follow_redirect!(headers: headers) if session.response.redirect?
    session.response.body
  end

  def resume_path(session)
    CGI.unescapeHTML(session.response.body[%r{href="http://www\.example\.com(/start/resume\?token=[^"]+)"}, 1])
  end

  it "walks a visitor through the steps that apply" do
    visitor.get("/start")
    expect(visitor.response.body).to include("<h1>Account</h1>", 'type="email"', 'value="0"')
    expect(answer(visitor, "account", { email: "ada@example.test" })).to include("<h1>Plan</h1>", 'value="50"')
    expect(answer(visitor, "plan", { plan: "free" })).to include("All done")
  end

  it "shows what is wrong and keeps what was typed" do
    answer(visitor, "account", { email: "ada@example.test" })
    answer(visitor, "plan", { plan: "pro" })
    body = answer(visitor, "team", { seats: "99" })
    expect(visitor.response.status).to eq(422)
    expect(body).to include("Seats is out of range", 'value="99"', 'aria-describedby="answers_seats_error"')
  end

  it "keeps one progress per signed-in user, on any device" do
    ada = { "X-User" => "ada" }
    answer(visitor, "account", { email: "ada@example.test" }, headers: ada)
    other = browser
    other.get("/start", headers: ada)
    expect(other.response.body).to include("<h1>Plan</h1>")
    expect(records.pluck(:subject_id)).to eq(["ada"])
  end

  it "goes back with the earlier answer filled in" do
    answer(visitor, "account", { email: "ada@example.test" })
    post(visitor, "/start/back", {})
    visitor.follow_redirect!
    expect(visitor.response.body).to include("<h1>Account</h1>", 'value="ada@example.test"')
  end

  it "sends a page that is out of date to the current step" do
    answer(visitor, "account", { email: "ada@example.test" })
    expect(answer(visitor, "account", { email: "eve@example.test" })).to include("<h1>Plan</h1>")
    expect(records.first.onboarding_state.dig("data", "email")).to eq("ada@example.test")
  end

  it "continues in another browser with the link" do
    answer(visitor, "account", { email: "ada@example.test" })
    other = browser
    other.get(resume_path(visitor))
    other.follow_redirect!
    expect(other.response.body).to include("<h1>Plan</h1>")
  end

  it "does not open the progress of a user to whoever has the link" do
    visitor.get("/start", headers: { "X-User" => "ada" })
    path = resume_path(visitor)
    statuses = [{}, { "X-User" => "eve" }, { "X-User" => "ada" }].map { |user| browser.get(path, headers: user) }
    expect(statuses).to eq([404, 404, 302])
  end

  it "answers 404 to a forged link" do
    ["/start/resume?token=a.b", "/start/resume", "/start/resume?token[]=a"].each do |path|
      expect(visitor.get(path)).to eq(404)
    end
  end

  it "calls on_complete once, with the progress" do
    finished = []
    settings.merge!(on_complete: ->(progress) { finished << progress.data }, finish_path: "/home")
    answer(visitor, "account", { email: "ada@example.test" })
    2.times { post(visitor, "/start", { step: "plan", answers: { plan: "free" } }) }
    expect(finished).to eq([{ email: "ada@example.test", plan: "free" }])
    expect(visitor.get("/start")).to eq(302)
  end

  it "does not finish when on_complete fails" do
    settings.on_complete = ->(_progress) { raise IOError, "no disk" }
    answer(visitor, "account", { email: "ada@example.test" })
    expect { answer(visitor, "plan", { plan: "free" }) }.to raise_error(IOError)
    expect(records.first.completed_at).to be_nil
  end

  it "keeps the answers and the tokens out of the log" do
    answer(visitor, "account", { email: "ada@example.test" })
    visitor.get(resume_path(visitor))
    log = HostApp::LOG.string
    expect([log.include?("[FILTERED]"), log.include?("ada@example.test"), log.include?("token=ey")])
      .to eq([true, false, false])
  end

  it "ignores answers that are not a form" do
    post(visitor, "/start", { step: "account", answers: "x" })
    expect(visitor.response.status).to eq(422)
    expect(post(visitor, "/start", { step: "nope" })).to eq(303)
    expect(post(visitor, "/start", { step: "account", answers: { email: "a" * 10_001 } })).to eq(413)
  end

  it "reads the row again once it holds the lock" do
    progress = described_class.wizard.open("ada")
    store = Trysac::RailsOnboardingEngine::RecordStore.new
    state = records.cache do
      store.fetch(progress.id)
      records.connection.raw_connection.execute("UPDATE onboarding_progresses SET onboarding_state = " \
                                                "json_set(onboarding_state, '$.percent', 50)")
      store.locked(progress.id) { store.fetch(progress.id) }
    end
    expect(state.percent).to eq(50)
  end

  it "rejects a form that does not come from its page" do
    visitor.get("/start")
    expect { visitor.post("/start", params: { step: "account" }) }
      .to raise_error(ActionController::InvalidAuthenticityToken)
  end

  it "starts again when the progress was deleted" do
    answer(visitor, "account", { email: "ada@example.test" })
    Trysac::RailsOnboardingEngine::RecordStore.new.forget(records.first.subject_id)
    visitor.get("/start")
    expect(visitor.response.body).to include("<h1>Account</h1>")
  end
end
