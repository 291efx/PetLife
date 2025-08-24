import UIKit

final class EventDetailViewController: UIViewController {

    private var event: Event

    private let titleField: UITextField = {
        let tf = UITextField()
        tf.placeholder = "Título"
        tf.borderStyle = .roundedRect
        return tf
    }()

    private let notesView: UITextView = {
        let tv = UITextView()
        tv.layer.borderColor = UIColor.separator.cgColor
        tv.layer.borderWidth = 1
        tv.layer.cornerRadius = 8
        tv.font = .systemFont(ofSize: 16)
        return tv
    }()

    private let datePicker: UIDatePicker = {
        let dp = UIDatePicker()
        dp.datePickerMode = .dateAndTime
        dp.minimumDate = Date(timeIntervalSince1970: 0) // permitir pasado
        dp.preferredDatePickerStyle = .wheels
        return dp
    }()

    private let doneSwitch = UISwitch()
    private let preSwitch  = UISwitch()

    private let saveButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Guardar cambios", for: .normal)
        b.backgroundColor = .systemBlue
        b.tintColor = .white
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return b
    }()

    private let deleteButton: UIButton = {
        let b = UIButton(type: .system)
        b.setTitle("Eliminar", for: .normal)
        b.backgroundColor = .systemRed
        b.tintColor = .white
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return b
    }()

    init(event: Event) {
        self.event = event
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Detalle"
        view.backgroundColor = .systemBackground

        titleField.text = event.title
        notesView.text  = event.notes
        datePicker.date = event.date
        doneSwitch.isOn = event.done
        preSwitch.isOn  = event.preReminder10m

        let doneRow = UIStackView(arrangedSubviews: [UILabel(text: "Completado"), doneSwitch])
        doneRow.axis = .horizontal
        doneRow.distribution = .equalSpacing

        let preRow = UIStackView(arrangedSubviews: [UILabel(text: "Recordar 10 min antes"), preSwitch])
        preRow.axis = .horizontal
        preRow.distribution = .equalSpacing

        let stack = UIStackView(arrangedSubviews: [titleField, notesView, datePicker, doneRow, preRow, saveButton, deleteButton])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16)
        ])
        notesView.heightAnchor.constraint(equalToConstant: 120).isActive = true

        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        deleteButton.addTarget(self, action: #selector(deleteTapped), for: .touchUpInside)
    }

    @objc private func saveTapped() {
        let newTitle = (titleField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newTitle.isEmpty else { return show("El título no puede estar vacío.") }
        let newNotes = notesView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let newDate  = datePicker.date
        let newDone  = doneSwitch.isOn
        let wantsPre = preSwitch.isOn

        var updated = event
        updated.title = newTitle
        updated.notes = newNotes.isEmpty ? nil : newNotes
        updated.date  = newDate
        updated.done  = newDone
        updated.preReminder10m = wantsPre

        // (1) Actualizar campos principales
        EventsFirebaseService.shared.updateEvent(updated)

        // (2) Toggle done si cambió
        if event.done != newDone {
            EventsFirebaseService.shared.toggleDone(eventId: event.id, done: newDone)
        }

        // (3) Cancelar notificaciones existentes
        if let nid = event.notificationId { NotificationManager.cancel(id: nid) }
        if let pnid = event.preNotificationId { NotificationManager.cancel(id: pnid) }

        // (4) Reprogramar si corresponde
        var newMainId: String? = nil
        var newPreId: String?  = nil
        if !newDone && newDate > Date() {
            newMainId = NotificationManager.schedule(title: newTitle, body: updated.notes, date: newDate)
            if wantsPre {
                let preDate = newDate.addingTimeInterval(-600)
                if preDate > Date() {
                    newPreId = NotificationManager.schedule(title: "Pronto: \(newTitle)",
                                                            body: updated.notes,
                                                            date: preDate)
                }
            }
        }
        EventsFirebaseService.shared.reschedule(eventId: event.id, newDate: newDate, mainId: newMainId, preId: newPreId)

        event = updated
        navigationController?.popViewController(animated: true)
    }

    @objc private func deleteTapped() {
        if let nid = event.notificationId { NotificationManager.cancel(id: nid) }
        if let pnid = event.preNotificationId { NotificationManager.cancel(id: pnid) }
        EventsFirebaseService.shared.deleteEvent(id: event.id) { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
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
