import UIKit

final class AddEventViewController: UIViewController {
    var onSaved: (() -> Void)?

    private let titleField: UITextField = {
        let tf = UITextField()
        tf.placeholder = "Título del evento"
        tf.borderStyle = .roundedRect
        tf.autocapitalizationType = .sentences
        return tf
    }()

    private let notesView: UITextView = {
        let tv = UITextView()
        tv.layer.borderColor = UIColor.separator.cgColor
        tv.layer.borderWidth = 1
        tv.layer.cornerRadius = 8
        tv.font = .systemFont(ofSize: 16)
        tv.text = ""
        return tv
    }()

    private let datePicker: UIDatePicker = {
        let dp = UIDatePicker()
        dp.datePickerMode = .dateAndTime
        dp.minimumDate = Date()
        dp.preferredDatePickerStyle = .wheels
        return dp
    }()

    private let preSwitch: UISwitch = UISwitch()

    private let saveButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setTitle("Guardar", for: .normal)
        btn.titleLabel?.font = .boldSystemFont(ofSize: 18)
        btn.backgroundColor = .systemBlue
        btn.tintColor = .white
        btn.layer.cornerRadius = 10
        btn.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return btn
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Nuevo Evento"
        view.backgroundColor = .systemBackground

        let preRow = UIStackView(arrangedSubviews: [UILabel(text: "Recordar 10 min antes"), preSwitch])
        preRow.axis = .horizontal
        preRow.distribution = .equalSpacing

        let stack = UIStackView(arrangedSubviews: [titleField, notesView, datePicker, preRow, saveButton])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16)
        ])
        notesView.heightAnchor.constraint(equalToConstant: 110).isActive = true

        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        NotificationManager.requestAuthorizationIfNeeded()
    }

    @objc private func saveTapped() {
        let title = (titleField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { show("El título no puede estar vacío."); return }
        let notes = notesView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let date = datePicker.date
        let wantsPre = preSwitch.isOn

        EventsFirebaseService.shared.createEvent(title: title,
                                                 date: date,
                                                 notes: notes,
                                                 preReminder10m: wantsPre) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success(let ev):
                    // Notificación principal
                    let mainId = NotificationManager.schedule(title: ev.title,
                                                              body: ev.notes?.isEmpty == true ? nil : ev.notes,
                                                              date: ev.date)

                    // Pre-notificación (-10m) solo si está habilitada y el tiempo es futuro
                    var preId: String? = nil
                    if wantsPre {
                        let preDate = ev.date.addingTimeInterval(-600) // 10 min
                        if preDate > Date() {
                            preId = NotificationManager.schedule(title: "Pronto: \(ev.title)",
                                                                 body: ev.notes,
                                                                 date: preDate)
                        }
                    }

                    EventsFirebaseService.shared.setNotificationIds(eventId: ev.id, mainId: mainId, preId: preId)
                    self.onSaved?()
                    self.navigationController?.popViewController(animated: true)

                case .failure(let err):
                    self.show(err.localizedDescription)
                }
            }
        }
    }

    private func show(_ msg: String) {
        let a = UIAlertController(title: "Aviso", message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }
}

private extension UILabel {
    convenience init(text: String) {
        self.init(frame: .zero)
        self.text = text
        self.font = .systemFont(ofSize: 16)
    }
}
