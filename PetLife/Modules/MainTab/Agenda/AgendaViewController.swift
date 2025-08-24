import UIKit
import FirebaseFirestore

final class AgendaViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate {

    // Segmento visible
    private enum Segment: Int { case pending = 0, completed = 1 }

    // Buckets de "Pendientes"
    private enum PendingBucket: Int, CaseIterable {
        case today = 0, tomorrow = 1, upcoming = 2
        var title: String {
            switch self {
            case .today:    return "Hoy"
            case .tomorrow: return "Mañana"
            case .upcoming: return "Próximos"
            }
        }
    }

    // MARK: - UI
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    private let headerContainer = UIView()
    private let segmented: UISegmentedControl = {
        let sg = UISegmentedControl(items: ["Pendientes", "Completadas"])
        sg.selectedSegmentIndex = 0
        return sg
    }()
    private let searchBar: UISearchBar = {
        let sb = UISearchBar()
        sb.placeholder = "Buscar por título o descripción"
        sb.autocapitalizationType = .none
        return sb
    }()
    private let emptyLabel: UILabel = {
        let lb = UILabel()
        lb.text = "Sin eventos.\nToca “Agregar” para crear uno."
        lb.textAlignment = .center
        lb.textColor = .secondaryLabel
        lb.numberOfLines = 0
        lb.isHidden = true
        return lb
    }()

    // MARK: - Datos
    private var segment: Segment = .pending { didSet { updateEmptyStateAndReload() } }
    private var allEvents: [Event] = [] { didSet { regroup() } }
    private var grad: CAGradientLayer?
    // Pendientes agrupados y completados
    private var pendingSections: [[Event]] = Array(repeating: [], count: PendingBucket.allCases.count)
    private var completedList: [Event] = []

    // Filtrados (por búsqueda)
    private var filteredPendingSections: [[Event]] = Array(repeating: [], count: PendingBucket.allCases.count)
    private var filteredCompletedList: [Event] = []

    // Búsqueda
    private var query: String = "" { didSet { applyFilterAndReload() } }

    // Firestore
    private var listener: ListenerRegistration?

    // Fecha/hora
    private lazy var df: DateFormatter = {
        let d = DateFormatter()
        d.locale = .current
        d.dateStyle = .medium
        d.timeStyle = .short
        return d
    }()

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        grad = addAppGradientBackground()
        // Título centrado en la barra + botones
        navigationController?.navigationBar.prefersLargeTitles = false
        navigationItem.title = "Agendar"
        navigationItem.leftBarButtonItem  = UIBarButtonItem(title: "Salir",   style: .plain, target: self, action: #selector(logoutTapped))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Agregar", style: .plain, target: self, action: #selector(addTapped))

        // Header (segmented + search) como tableHeaderView
        buildHeader()

        // Tabla
        view.addSubview(tableView)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.dataSource = self
        tableView.delegate = self

        // Empty state
        view.addSubview(emptyLabel)
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])

        // Eventos UI
        segmented.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        searchBar.delegate = self

        // Firestore realtime
        listener = EventsFirebaseService.shared.listenAll { [weak self] res in
            DispatchQueue.main.async {
                switch res {
                case .success(let items):
                    self?.allEvents = items.sorted { $0.date < $1.date }
                case .failure(let e):
                    print("Listen error:", e.localizedDescription)
                }
            }
        }
    }

    deinit { listener?.remove() }

    // Header builder
    private func buildHeader() {
        // Limpia por si se reconstruye
        headerContainer.subviews.forEach { $0.removeFromSuperview() }

        let stack = UIStackView(arrangedSubviews: [segmented, searchBar])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        headerContainer.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -8)
        ])

        headerContainer.layoutIfNeeded()
        let size = headerContainer.systemLayoutSizeFitting(
            CGSize(width: view.bounds.width, height: UIView.layoutFittingCompressedSize.height)
        )
        headerContainer.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: size.height)
        tableView.tableHeaderView = headerContainer
    }

    // Reajusta header si cambia el layout (rotación, etc.)
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        grad = addAppGradientBackground()
        guard let header = tableView.tableHeaderView else { return }
        let newSize = header.systemLayoutSizeFitting(
            CGSize(width: tableView.bounds.width, height: UIView.layoutFittingCompressedSize.height)
        )
        if header.frame.height != newSize.height {
            header.frame.size.height = newSize.height
            tableView.tableHeaderView = header
        }
    }

    // MARK: - Agrupar y filtrar
    private func regroup() {
        var pendToday: [Event] = []
        var pendTomorrow: [Event] = []
        var pendUpcoming: [Event] = []
        var completed: [Event] = []

        let cal = Calendar.current
        let now = Date()
        let todayStart = cal.startOfDay(for: now)
        let tomorrowStart = cal.date(byAdding: .day, value: 1, to: todayStart)!

        for e in allEvents {
            if e.done {
                completed.append(e)
            } else {
                let d = cal.startOfDay(for: e.date)
                if d == todayStart { pendToday.append(e) }
                else if d == tomorrowStart { pendTomorrow.append(e) }
                else if e.date > tomorrowStart { pendUpcoming.append(e) }
                else { pendToday.append(e) } // pendientes en pasado → "Hoy"
            }
        }

        pendingSections[PendingBucket.today.rawValue]    = pendToday
        pendingSections[PendingBucket.tomorrow.rawValue] = pendTomorrow
        pendingSections[PendingBucket.upcoming.rawValue] = pendUpcoming
        completedList = completed

        applyFilterAndReload()
    }

    private func applyFilterAndReload() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty {
            filteredPendingSections = pendingSections
            filteredCompletedList   = completedList
        } else {
            func matches(_ e: Event) -> Bool {
                let t = e.title.lowercased()
                let n = (e.notes ?? "").lowercased()
                return t.contains(q) || n.contains(q)
            }
            filteredPendingSections = pendingSections.map { $0.filter(matches) }
            filteredCompletedList   = completedList.filter(matches)
        }
        updateEmptyStateAndReload()
    }

    private func updateEmptyStateAndReload() {
        switch segment {
        case .pending:
            let count = filteredPendingSections.flatMap { $0 }.count
            emptyLabel.isHidden = count > 0
        case .completed:
            emptyLabel.isHidden = !filteredCompletedList.isEmpty
        }
        tableView.reloadData()
    }

    // MARK: - Actions
    @objc private func addTapped() {
        let add = AddEventViewController()
        add.onSaved = { [weak self] in self?.tableView.setContentOffset(.zero, animated: true) }
        navigationController?.pushViewController(add, animated: true)
    }

    @objc private func logoutTapped() {
        (tabBarController as? MainTabBarController)?.performLogout()
    }

    @objc private func segmentChanged() {
        segment = (segmented.selectedSegmentIndex == 0) ? .pending : .completed
    }

    // MARK: - SearchBar
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        query = searchText
    }
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }

    // MARK: - Helpers
    private func event(at indexPath: IndexPath) -> Event {
        switch segment {
        case .pending:
            return filteredPendingSections[indexPath.section][indexPath.row]
        case .completed:
            return filteredCompletedList[indexPath.row]
        }
    }

    // MARK: - UITableViewDataSource
    func numberOfSections(in tableView: UITableView) -> Int {
        switch segment {
        case .pending:   return PendingBucket.allCases.count
        case .completed: return filteredCompletedList.isEmpty ? 0 : 1
        }
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch segment {
        case .pending:
            return filteredPendingSections[section].isEmpty ? nil : PendingBucket(rawValue: section)?.title
        case .completed:
            return filteredCompletedList.isEmpty ? nil : "Completados"
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch segment {
        case .pending:   return filteredPendingSections[section].count
        case .completed: return filteredCompletedList.count
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let e = event(at: indexPath)
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var cfg = cell.defaultContentConfiguration()

        var titleText = e.title
        if e.preReminder10m { titleText = "⏰ " + titleText }

        if e.done {
            let attr = NSMutableAttributedString(string: titleText)
            attr.addAttribute(.strikethroughStyle, value: 2, range: NSRange(location: 0, length: attr.length))
            cfg.attributedText = attr
            cfg.secondaryText = "Completado • \(df.string(from: e.date))"
        } else {
            cfg.text = titleText
            cfg.secondaryText = df.string(from: e.date)
        }

        cell.contentConfiguration = cfg
        cell.accessoryType = e.done ? .checkmark : .disclosureIndicator
        return cell
    }

    // MARK: - UITableViewDelegate
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        navigationController?.pushViewController(EventDetailViewController(event: event(at: indexPath)), animated: true)
    }

    // MARK: - Swipe actions (Completar/Deshacer, Reprogramar, Eliminar)
    func tableView(_ tableView: UITableView,
                   trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let e = event(at: indexPath)

        // ¿En qué estado estamos?
        let isPendingRow = (segment == .pending) && !e.done
        let doneTitle = isPendingRow ? "Completar" : "Deshacer"

        // Completar / Deshacer
        let doneAction = UIContextualAction(style: .normal, title: doneTitle) { _,_,finish in
            if isPendingRow {
                // Completar → cancelar notificaciones
                if let nid = e.notificationId { NotificationManager.cancel(id: nid) }
                if let pnid = e.preNotificationId { NotificationManager.cancel(id: pnid) }
                EventsFirebaseService.shared.toggleDone(eventId: e.id, done: true) { _ in
                    EventsFirebaseService.shared.setNotificationIds(eventId: e.id, mainId: nil, preId: nil)
                }
            } else {
                // Deshacer → reprograma si la fecha es futura
                var mainId: String? = nil
                var preId:  String? = nil
                if e.date > Date() {
                    mainId = NotificationManager.schedule(title: e.title, body: e.notes, date: e.date)
                    if e.preReminder10m {
                        let preDate = e.date.addingTimeInterval(-600)
                        if preDate > Date() {
                            preId = NotificationManager.schedule(title: "Pronto: \(e.title)", body: e.notes, date: preDate)
                        }
                    }
                }
                EventsFirebaseService.shared.toggleDone(eventId: e.id, done: false) { _ in
                    EventsFirebaseService.shared.setNotificationIds(eventId: e.id, mainId: mainId, preId: preId)
                }
            }
            finish(true)
        }
        doneAction.backgroundColor = isPendingRow ? .systemGreen : .systemOrange

        // Reprogramar
        let reprog = UIContextualAction(style: .normal, title: "Reprogramar") { [weak self] _,_,finish in
            guard let self else { finish(false); return }
            let sheet = RescheduleViewController()
            sheet.initialDate = max(e.date, Date())
            sheet.onPick = { newDate in
                // Cancela anteriores
                if let nid = e.notificationId { NotificationManager.cancel(id: nid) }
                if let pnid = e.preNotificationId { NotificationManager.cancel(id: pnid) }

                // Si queda pendiente, reprograma
                var mainId: String? = nil
                var preId:  String? = nil
                if !e.done {
                    mainId = NotificationManager.schedule(title: e.title, body: e.notes, date: newDate)
                    if e.preReminder10m {
                        let preDate = newDate.addingTimeInterval(-600)
                        if preDate > Date() {
                            preId = NotificationManager.schedule(title: "Pronto: \(e.title)", body: e.notes, date: preDate)
                        }
                    }
                }
                EventsFirebaseService.shared.reschedule(eventId: e.id, newDate: newDate, mainId: mainId, preId: preId)
            }
            let nav = UINavigationController(rootViewController: sheet)
            nav.modalPresentationStyle = .pageSheet
            self.present(nav, animated: true)
            finish(true)
        }
        reprog.backgroundColor = .systemBlue

        // Eliminar
        let delete = UIContextualAction(style: .destructive, title: "Eliminar") { _,_,finish in
            if let nid = e.notificationId { NotificationManager.cancel(id: nid) }
            if let pnid = e.preNotificationId { NotificationManager.cancel(id: pnid) }
            EventsFirebaseService.shared.deleteEvent(id: e.id) { _ in }
            finish(true)
        }

        let config = UISwipeActionsConfiguration(actions: [delete, reprog, doneAction])
        config.performsFirstActionWithFullSwipe = false
        return config
    }
}
