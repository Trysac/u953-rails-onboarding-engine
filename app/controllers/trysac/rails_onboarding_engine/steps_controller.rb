# frozen_string_literal: true

module Trysac
  module RailsOnboardingEngine
    # Shows the current step of the visitor and receives its answers. The whole wizard lives at one address, so the
    # step shown is always the one the server expects.
    class StepsController < Web.config.onboarding.parent_controller.constantize
      # Session key with the progress of a visitor who has not signed in.
      SESSION_KEY = "onboarding_progress_id"

      # Errors of a page that is out of date: the visitor is sent to the current step.
      STALE = %i[wrong_step unknown_step already_completed].freeze

      layout -> { Web.config.onboarding.layout }
      protect_from_forgery with: :exception
      rescue_from Error, with: :recover
      before_action { response.headers["Cache-Control"] = "no-store" }
      helper_method :resume_link
      delegate :anonymous?, to: :wizard, private: true
      helper_method :anonymous?

      def show
        progress = current_progress
        return finish if progress.complete?

        present(progress, progress.step_data.fetch(progress.current_step, {}), {})
      end

      def submit
        result = wizard.submit(current_progress.id, params[:step].to_s, submitted_answers)
        return redirect_to(root_path, status: :see_other) if result.ok?

        present(result.progress, submitted_answers, result.errors)
        render :show, status: :unprocessable_content
      end

      def back
        wizard.back(current_progress.id)
        redirect_to root_path, status: :see_other
      end

      # A link opens a progress without signing in only when nobody signed in to start it.
      def resume
        progress = wizard.engine.resume(params[:token])
        if wizard.anonymous?(progress)
          session[SESSION_KEY] = progress.id
        else
          check_owner!(progress)
        end
        redirect_to root_path
      end

      private

      def wizard
        @wizard ||= Web.wizard
      end

      def check_owner!(progress)
        raise Error.new(:invalid_token, "The link belongs to someone else") if progress.subject_id != subject.to_s
      end

      def present(progress, answers, errors)
        @progress = progress
        @step = wizard.engine.flow.find_step(progress.current_step)
        @answers = answers
        @errors = errors
      end

      def subject
        Web.config.onboarding.subject&.call(self)
      end

      def current_progress
        return wizard.open(subject) unless subject.nil?

        progress = visitor_progress || wizard.open(nil)
        session[SESSION_KEY] = progress.id
        progress
      end

      def visitor_progress
        session[SESSION_KEY] && wizard.engine.load(session[SESSION_KEY])
      rescue Error => e
        raise unless e.code == :not_found
      end

      def submitted_answers
        answers = params[:answers]
        return {} unless answers.is_a?(ActionController::Parameters)

        answers.permit(*wizard.engine.flow.steps.flat_map { |step| step.fields.keys }).to_h.symbolize_keys
      end

      def resume_link(progress)
        resume_url(token: wizard.engine.resume_token(progress))
      end

      def finish
        path = Web.config.onboarding.finish_path
        path ? redirect_to(path) : render(:done)
      end

      def recover(error)
        return redirect_to(root_path, status: :see_other) if STALE.include?(error.code)

        case error.code
        when :invalid_token, :token_expired, :not_found then render :expired, status: :not_found
        when :payload_too_large then head :content_too_large
        else raise error
        end
      end
    end
  end
end
