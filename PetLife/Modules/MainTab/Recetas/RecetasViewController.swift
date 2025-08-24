import UIKit
import FirebaseFirestore
import FirebaseAuth

extension Notification.Name { static let recipeCreated = Notification.Name("RecipeCreated") }

final class RecetasViewController: UIViewController,
                                   UICollectionViewDataSource,
                                   UICollectionViewDelegate,
                                   UICollectionViewDataSourcePrefetching {

    private var collectionView: UICollectionView!
    private var grad: CAGradientLayer?
    private let refresher = UIRefreshControl()

    private let segmented: UISegmentedControl = {
        let s = UISegmentedControl(items: ["Publicaciones", "Mis recetas"])
        s.selectedSegmentIndex = 0
        return s
    }()
    private let header = UIView()

    // Data
    private var publicRecipes: [Recipe] = []
    private var myRecipes: [Recipe] = []

    // Paginación
    private var lastPublicDoc: DocumentSnapshot?
    private var isLoadingPage = false
    private let pageSize = 20

    // Listener “Mis recetas”
    private var myListener: ListenerRegistration?

    private let emptyLabel: UILabel = {
        let lb = UILabel()
        lb.text = "Sin recetas para mostrar."
        lb.textAlignment = .center
        lb.textColor = .secondaryLabel
        lb.numberOfLines = 0
        lb.isHidden = true
        return lb
    }()

    // Tags de subviews
    private let shadowTag = 100, cardTag = 101, imageTag = 102,
                metaTag = 106, titleTag = 103, descTag = 104, badgeTag = 105, menuTag = 107

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Recetas"
        view.backgroundColor = .systemBackground
        grad = addAppGradientBackground()

        navigationItem.leftBarButtonItem  = UIBarButtonItem(title: "Salir",   style: .plain, target: self, action: #selector(logoutTapped))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Agregar", style: .plain, target: self, action: #selector(addTapped))

        buildHeader()

        collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
        collectionView.backgroundColor = .systemBackground
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: header.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        collectionView.register(UICollectionViewCell.self, forCellWithReuseIdentifier: "cell")
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.prefetchDataSource = self

        // Pull-to-refresh
        collectionView.refreshControl = refresher
        refresher.addTarget(self, action: #selector(refreshTriggered), for: .valueChanged)

        view.addSubview(emptyLabel)
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])

        // Data inicial
        attachMyListener()
        loadFirstPublicPage()

        NotificationCenter.default.addObserver(self, selector: #selector(onRecipeCreated), name: .recipeCreated, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appCameForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        grad?.frame = view.bounds
        // margen para tab bar
        let tabH = tabBarController?.tabBar.frame.height ?? 0
        let bottom = tabH + view.safeAreaInsets.bottom + 20
        collectionView.contentInset = UIEdgeInsets(top: 8, left: 0, bottom: bottom, right: 0)
        collectionView.scrollIndicatorInsets = collectionView.contentInset
    }

    deinit { myListener?.remove(); NotificationCenter.default.removeObserver(self) }

    // MARK: Header
    private func buildHeader() {
        header.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(header)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(container)
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: header.topAnchor, constant: 10),
            container.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 16),
            container.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -16),
            container.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -8)
        ])

        let stack = UIStackView(arrangedSubviews: [segmented])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        segmented.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
    }

    // MARK: Data
    private func attachMyListener() {
        myListener?.remove()
        myListener = RecipesFirebaseService.shared.listenMine { [weak self] result in
            DispatchQueue.main.async {
                if case .success(let arr) = result { self?.myRecipes = arr; self?.reload() }
            }
        }
    }

    @objc private func refreshTriggered() {
        if segmented.selectedSegmentIndex == 0 { loadFirstPublicPage() }
        else { refresher.endRefreshing() } // el listener actualiza “Mis recetas”
    }

    @objc private func appCameForeground() {
        if segmented.selectedSegmentIndex == 0 { loadFirstPublicPage() }
    }

    private func loadFirstPublicPage() {
        guard !isLoadingPage else { return }
        isLoadingPage = true
        lastPublicDoc = nil
        RecipesFirebaseService.shared.fetchPublicPage(limit: pageSize, startAfter: nil) { [weak self] result in
            DispatchQueue.main.async {
                self?.refresher.endRefreshing()
                self?.isLoadingPage = false
                switch result {
                case .success(let tuple):
                    self?.publicRecipes = tuple.0
                    self?.lastPublicDoc = tuple.1
                    self?.reload()
                case .failure(let e):
                    print("fetchPublicPage error:", e.localizedDescription)
                }
            }
        }
    }

    private func loadNextPublicPageIfNeeded(currentIndex: Int) {
        guard segmented.selectedSegmentIndex == 0 else { return }
        guard !isLoadingPage, let _ = lastPublicDoc else { return }
        if currentIndex >= publicRecipes.count - 4 {
            isLoadingPage = true
            RecipesFirebaseService.shared.fetchPublicPage(limit: pageSize, startAfter: lastPublicDoc) { [weak self] result in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.isLoadingPage = false
                    switch result {
                    case .success(let tuple):
                        self.publicRecipes.append(contentsOf: tuple.0)
                        self.lastPublicDoc = tuple.1
                        self.collectionView.reloadData()
                    case .failure(let e):
                        print("next page error:", e.localizedDescription)
                    }
                }
            }
        }
    }

    private func currentData() -> [Recipe] {
        segmented.selectedSegmentIndex == 0 ? publicRecipes : myRecipes
    }

    private func reload() {
        emptyLabel.isHidden = !currentData().isEmpty
        collectionView.reloadData()
    }

    @objc private func segmentChanged() {
        if segmented.selectedSegmentIndex == 0 && publicRecipes.isEmpty { loadFirstPublicPage() }
        reload()
    }

    @objc private func addTapped() {
        navigationController?.pushViewController(AddRecipeViewController(), animated: true)
    }

    @objc private func logoutTapped() {
        do {
            try Auth.auth().signOut()
            (tabBarController as? MainTabBarController)?.performLogout()
        } catch { alert(error.localizedDescription) }
    }

    @objc private func onRecipeCreated() {
        segmented.selectedSegmentIndex = 1 // Mis recetas
        reload()
        let top = CGPoint(x: 0, y: -collectionView.adjustedContentInset.top)
        collectionView.setContentOffset(top, animated: true)
    }

    // MARK: Layout (2 columnas)
    private func makeLayout() -> UICollectionViewLayout {
        UICollectionViewCompositionalLayout { _, env in
            let columns = 2
            let sectionInsets: CGFloat = 16 * 2
            let inter: CGFloat = 14
            let w = (env.container.effectiveContentSize.width - sectionInsets - inter) / CGFloat(columns)
            let cellHeight = max(160, min(205, w * 0.58 + 84))

            let itemSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                                  heightDimension: .fractionalHeight(1.0))
            let item = NSCollectionLayoutItem(layoutSize: itemSize)
            item.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)

            let groupSize = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1.0),
                                                   heightDimension: .absolute(cellHeight))
            let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitem: item, count: columns)
            group.interItemSpacing = .fixed(inter)

            let section = NSCollectionLayoutSection(group: group)
            section.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 16, bottom: 24, trailing: 16)
            return section
        }
    }

    // MARK: DataSource
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        currentData().count
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let r = currentData()[indexPath.item]
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "cell", for: indexPath)

        let shadowView: UIView
        let card: UIView
        let imageView: UIImageView
        let metaLabel: UILabel
        let titleLabel: UILabel
        let descLabel: UILabel
        let badge: UILabel
        let menuButton: UIButton

        if let existing = cell.contentView.viewWithTag(shadowTag) {
            shadowView = existing
            card = shadowView.viewWithTag(cardTag)!
            imageView = card.viewWithTag(imageTag) as! UIImageView
            metaLabel = card.viewWithTag(metaTag) as! UILabel
            titleLabel = card.viewWithTag(titleTag) as! UILabel
            descLabel = card.viewWithTag(descTag) as! UILabel
            badge = card.viewWithTag(badgeTag) as! UILabel
            menuButton = card.viewWithTag(menuTag) as! UIButton
        } else {
            shadowView = UIView(); shadowView.tag = shadowTag
            shadowView.layer.shadowColor = UIColor.black.withAlphaComponent(0.15).cgColor
            shadowView.layer.shadowOpacity = 0.25
            shadowView.layer.shadowRadius = 8
            shadowView.layer.shadowOffset = CGSize(width: 0, height: 2)

            card = UIView(); card.tag = cardTag
            card.backgroundColor = .secondarySystemBackground
            card.layer.cornerRadius = 14
            card.layer.masksToBounds = true

            imageView = UIImageView(); imageView.tag = imageTag
            imageView.contentMode = .scaleAspectFill; imageView.clipsToBounds = true
            imageView.image = UIImage(systemName: "photo")

            metaLabel = UILabel(); metaLabel.tag = metaTag
            metaLabel.font = .systemFont(ofSize: 11)
            metaLabel.textColor = .secondaryLabel
            metaLabel.numberOfLines = 1

            titleLabel = UILabel(); titleLabel.tag = titleTag
            titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
            titleLabel.numberOfLines = 2
            titleLabel.lineBreakMode = .byTruncatingTail

            descLabel = UILabel(); descLabel.tag = descTag
            descLabel.font = .systemFont(ofSize: 12)
            descLabel.textColor = .secondaryLabel
            descLabel.numberOfLines = 2
            descLabel.lineBreakMode = .byTruncatingTail

            badge = UILabel(); badge.tag = badgeTag
            badge.text = "PÚBLICA"
            badge.font = .systemFont(ofSize: 10, weight: .bold)
            badge.textColor = .systemGreen
            badge.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.15)
            badge.layer.cornerRadius = 6
            badge.layer.masksToBounds = true
            badge.translatesAutoresizingMaskIntoConstraints = false
            badge.isHidden = true

            // Botón menú “⋯”
            menuButton = UIButton(type: .system); menuButton.tag = menuTag
            menuButton.setImage(UIImage(systemName: "ellipsis"), for: .normal)
            menuButton.tintColor = .label
            menuButton.showsMenuAsPrimaryAction = true
            menuButton.translatesAutoresizingMaskIntoConstraints = false

            let vstack = UIStackView(arrangedSubviews: [imageView, metaLabel, titleLabel, descLabel])
            vstack.axis = .vertical; vstack.spacing = 6; vstack.translatesAutoresizingMaskIntoConstraints = false

            cell.contentView.addSubview(shadowView)
            shadowView.translatesAutoresizingMaskIntoConstraints = false
            shadowView.addSubview(card)
            card.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(vstack)
            card.addSubview(badge)
            card.addSubview(menuButton)

            NSLayoutConstraint.activate([
                shadowView.topAnchor.constraint(equalTo: cell.contentView.topAnchor),
                shadowView.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor),
                shadowView.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor),
                shadowView.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor),

                card.topAnchor.constraint(equalTo: shadowView.topAnchor),
                card.leadingAnchor.constraint(equalTo: shadowView.leadingAnchor),
                card.trailingAnchor.constraint(equalTo: shadowView.trailingAnchor),
                card.bottomAnchor.constraint(equalTo: shadowView.bottomAnchor),

                vstack.topAnchor.constraint(equalTo: card.topAnchor),
                vstack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
                vstack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
                vstack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),

                imageView.heightAnchor.constraint(equalTo: card.widthAnchor, multiplier: 0.58),

                badge.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
                badge.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 8),
                badge.heightAnchor.constraint(equalToConstant: 18),

                menuButton.topAnchor.constraint(equalTo: card.topAnchor, constant: 2),
                menuButton.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -2),
                menuButton.widthAnchor.constraint(equalToConstant: 36),
                menuButton.heightAnchor.constraint(equalToConstant: 36)
            ])
        }

        // Relleno
        titleLabel.text = r.title
        descLabel.text = r.description
        let author = r.authorName ?? "Usuario"
        let time = r.createdAt?.timeAgo() ?? ""
        metaLabel.text = time.isEmpty ? author : "\(author) • \(time)"

        imageView.image = UIImage(systemName: "photo")
        ImageLoader.shared.setImage(from: r.imageURL, into: imageView, placeholder: UIImage(systemName: "photo"))

        if segmented.selectedSegmentIndex == 1 && r.isPublic { badge.isHidden = false } else { badge.isHidden = true }

        // Configurar menú en el botón
        (card.viewWithTag(menuTag) as? UIButton)?.menu = makeMenu(for: r)

        loadNextPublicPageIfNeeded(currentIndex: indexPath.item)
        return cell
    }

    // MARK: Menú para cada tarjeta
    private func makeMenu(for r: Recipe) -> UIMenu {
        let isMine = r.ownerId == Auth.auth().currentUser?.uid
        let isPublicTab = segmented.selectedSegmentIndex == 0

        var actions: [UIAction] = []

        let ver = UIAction(title: "Ver", image: UIImage(systemName: "eye")) { [weak self] _ in
            self?.navigationController?.pushViewController(RecipeDetailViewController(recipe: r), animated: true)
        }
        actions.append(ver)

        if isPublicTab {
            if !isMine {
                let save = UIAction(title: "Guardar en mis recetas", image: UIImage(systemName: "tray.and.arrow.down")) { [weak self] _ in
                    self?.savePublicToMine(r)
                }
                actions.append(save)
            }
        } else {
            let title = r.isPublic ? "Dejar de compartir" : "Compartir"
            let icon  = UIImage(systemName: r.isPublic ? "lock.fill" : "globe")
            let share = UIAction(title: title, image: icon) { [weak self] _ in
                self?.toggleSharing(for: r, makePublic: !r.isPublic)
            }
            actions.append(share)
        }

        return UIMenu(title: "", children: actions)
    }

    // MARK: Prefetch
    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
        let urls = indexPaths.compactMap { idx -> URL? in
            let r = currentData()[idx.item]
            guard let s = r.imageURL, let u = URL(string: s) else { return nil }
            return u
        }
        ImageLoader.shared.prefetch(urls: urls)
    }

    func collectionView(_ collectionView: UICollectionView, cancelPrefetchingForItemsAt indexPaths: [IndexPath]) {
        let urls = indexPaths.compactMap { idx -> URL? in
            let r = currentData()[idx.item]
            guard let s = r.imageURL, let u = URL(string: s) else { return nil }
            return u
        }
        ImageLoader.shared.cancelPrefetch(urls: urls)
    }

    // MARK: Acciones
    private func savePublicToMine(_ recipe: Recipe) {
        RecipesFirebaseService.shared.saveCopyOfPublicRecipe(recipe) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success: self?.alert("Guardada en tus recetas.")
                case .failure(let e): self?.alert(e.localizedDescription)
                }
            }
        }
    }

    private func toggleSharing(for recipe: Recipe, makePublic: Bool) {
        RecipesFirebaseService.shared.setPublic(recipeId: recipe.id, isPublic: makePublic) { [weak self] err in
            DispatchQueue.main.async {
                if let err = err { self?.alert(err.localizedDescription); return }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                self?.alert(makePublic ? "Receta compartida públicamente." : "La receta ya no es pública.")
                if self?.segmented.selectedSegmentIndex == 0 { self?.loadFirstPublicPage() }
            }
        }
    }

    private func alert(_ msg: String) {
        let a = UIAlertController(title: "Aviso", message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }

    // Tap normal → ver detalle
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let r = currentData()[indexPath.item]
        navigationController?.pushViewController(RecipeDetailViewController(recipe: r), animated: true)
    }
}

