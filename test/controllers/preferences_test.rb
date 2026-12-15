require "test_helper"

class PreferencesTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "preferences are saved, and blanks mean the app's defaults" do
    get preferences_path
    assert_response :success

    patch preferences_path, params: { user: { default_model: "openai:test-model", default_mode: "plan", custom_instructions: "  Be brief.  " } }
    assert_redirected_to preferences_path
    assert_equal [ "openai:test-model", "plan", "Be brief." ], @user.reload.values_at(:default_model, :default_mode, :custom_instructions)

    patch preferences_path, params: { user: { default_model: "", custom_instructions: " " } }
    assert_nil @user.reload.default_model
    assert_nil @user.custom_instructions
  end

  test "an unknown mode or overlong instructions are refused" do
    patch preferences_path, params: { user: { default_mode: "yolo" } }
    assert_response :unprocessable_content

    patch preferences_path, params: { user: { custom_instructions: "x" * 2_001 } }
    assert_response :unprocessable_content
    assert_nil @user.reload.custom_instructions
  end

  test "a new chat starts with the user's model and mode" do
    @user.update!(default_model: "openai:test-model", default_mode: "manual")

    get new_chat_path
    assert_select "h1", "Hello, One" # the greeting controller adds the time of day in the browser
    assert_select "select[name=model] option[selected][value=?]", "openai:test-model"
    assert_select "input[name=mode][value=manual][checked]"
  end
end
