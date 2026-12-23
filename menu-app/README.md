# 3D Menu

A restaurant menu where the customer sees each dish in 3D, and on their own table at real size, before ordering. iPhone and iPad, iOS 17+. English, Portuguese and Spanish.

- **Staff** add dishes: name, price, section, photo and a 3D model.
- **3D models** come from scanning the dish (devices with LiDAR, all on the device) or from a USDZ file. Four sample dishes are included.
- **Customers** get a view with nothing to edit.
- Everything is saved on the device. No account, no server.

`Menu3D/`: `Models.swift` data and saving, `DishModel.swift` 3D loading and preview, `TableView.swift` AR, `ScanView.swift` scanning, `MenuEditorView.swift` and `DishEditor.swift` staff, `CustomerView.swift` customer.
`scripts/make_dishes.swift` builds the sample dishes; `scripts/l10n` builds the translations.

Debug builds accept `-demo YES -scene home|editor|customer|dish|table|settings -dish 0...3`.

The older prototype is in `../ar-app-scan` and `../restaurant-3d-menu`; this app does not use them.
