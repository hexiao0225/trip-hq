import SwiftUI

struct LoginScreen: View {
    @Environment(Store.self) private var store
    @State private var question = "Answer the sign-in question"
    @State private var answer = ""
    @State private var problem: String?
    @State private var busy = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text("Trip HQ").font(.largeTitle.bold())
            Text(question).foregroundStyle(Color.muted)
            SecureField("Answer", text: $answer)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .focused($focused)
                .onSubmit(submit)
                .padding(14)
                .card()
            if let problem { Text(problem).font(.subheadline).foregroundStyle(.red) }
            Button(action: submit) {
                Group { if busy { ProgressView().tint(.white) } else { Text("Sign in").fontWeight(.semibold) } }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(.white)
                    .background(Color.ink, in: .rect(cornerRadius: 14))
            }
            .disabled(busy || answer.nonBlank == nil)
            Spacer()
            Spacer()
        }
        .padding(24)
        .background(Color.page)
        .task {
            focused = true
            if let data = try? await API.send("GET", "login"),
               let body = try? JSONDecoder().decode([String: String].self, from: data) {
                question = body["question"] ?? question
            }
        }
    }

    private func submit() {
        guard !busy, answer.nonBlank != nil else { return }
        busy = true
        problem = nil
        Task {
            do { try await store.signIn(answer: answer) } catch { problem = Store.describe(error) }
            busy = false
        }
    }
}
