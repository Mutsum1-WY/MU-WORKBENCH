import SwiftUI

struct WeijianScreen: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.muColors) private var mu

    @State private var query: String = ""
    @State private var campus: String = ""
    @State private var sort: String = "hot"
    @State private var showSubmit: Bool = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MuCard {
                    VStack(spacing: 10) {
                        HStack(spacing: 8) {
                            TextField("搜索菜名、窗口、标签...", text: $query)
                                .textFieldStyle(.roundedBorder)
                                .submitLabel(.search)
                                .onSubmit { refresh() }
                            MuTactileButton(action: refresh) {
                                Text("搜索")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(mu.accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }

                        HStack(spacing: 6) {
                            let campuses = [("", "全部校区"), ("海淀", "海淀"), ("沙河", "沙河")]
                            ForEach(campuses, id: \.0) { c, lbl in
                                MuTactileButton(action: { campus = c; refresh() }) {
                                    MuChip(text: lbl, bgColor: campus == c ? mu.accent : mu.surface3, textColor: campus == c ? .white : mu.ink2)
                                }
                            }
                            Spacer()
                            if let wUrl = URL(string: WeijianClient.webUrl()) {
                                Link("网页版", destination: wUrl)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(mu.accent)
                            }
                            MuTactileButton(action: { showSubmit = true }) {
                                MuChip(text: "+ 投稿", bgColor: mu.accentSoft, textColor: mu.accent)
                            }
                        }
                    }
                }

                if vm.wjBusy {
                    ProgressView("正在加载柏油味鉴...")
                        .padding(.vertical, 24)
                } else if !vm.wjError.isEmpty {
                    MuCard(backgroundColor: mu.danger.opacity(0.12), borderColor: mu.danger) {
                        Text(vm.wjError).font(.system(size: 12)).foregroundColor(mu.danger)
                    }
                } else if vm.wjFoods.isEmpty {
                    MuCard {
                        Text("暂无菜品数据")
                            .font(.system(size: 13))
                            .foregroundColor(mu.ink2)
                    }
                } else {
                    ForEach(vm.wjFoods) { food in
                        MuTactileButton(action: {
                            Task { await vm.openWeijianDetail(id: food.id) }
                        }) {
                            MuCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(food.name)
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundColor(mu.ink)
                                        Spacer()
                                        if let p = food.avgPrice, p > 0 {
                                            Text("¥\(p)")
                                                .font(.system(size: 13, weight: .black))
                                                .foregroundColor(mu.accent)
                                        }
                                    }
                                    HStack(spacing: 6) {
                                        MuChip(text: "\(food.campus) · \(food.areaType)", bgColor: mu.surface3, textColor: mu.ink2)
                                        if !food.location.isEmpty {
                                            Text(food.location).font(.system(size: 11)).foregroundColor(mu.ink2)
                                        }
                                        Spacer()
                                        Label("\(food.rating)", systemImage: "star.fill")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(mu.warn)
                                        MuTactileButton(action: {
                                            Task { await vm.likeWeijianFood(id: food.id) }
                                        }) {
                                            Label("\(food.likesCount)", systemImage: vm.wjLikedIds.contains(food.id) ? "heart.fill" : "heart")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(vm.wjLikedIds.contains(food.id) ? mu.danger : mu.ink2)
                                        }
                                    }
                                    if !food.description.isEmpty {
                                        Text(food.description)
                                            .font(.system(size: 12))
                                            .foregroundColor(mu.ink2)
                                            .lineLimit(2)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .task { await vm.loadWeijianInitialIfNeeded() }
        .sheet(item: $vm.wjSelectedDetail) { detail in
            WeijianDetailSheet(vm: vm, detail: detail)
        }
        .sheet(isPresented: $showSubmit) {
            WeijianSubmitSheet(vm: vm)
        }
    }

    private func refresh() {
        Task { await vm.loadWeijianList(q: query, campus: campus, sort: sort) }
    }
}

private struct WeijianDetailSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    let detail: WeijianClient.FoodItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(detail.name).font(.title2.bold())
                    Text("\(detail.campus) · \(detail.areaType) · \(detail.location)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    if !detail.recommendedDishes.isEmpty {
                        Text("推荐菜品：\(detail.recommendedDishes)").font(.subheadline)
                    }
                    if !detail.description.isEmpty {
                        Text(detail.description).font(.body)
                    }
                    HStack {
                        Label("评分 \(detail.rating) / 5", systemImage: "star.fill")
                            .foregroundColor(.orange)
                        Spacer()
                        Button {
                            Task { await vm.likeWeijianFood(id: detail.id) }
                        } label: {
                            Label("\(detail.likesCount) 赞", systemImage: "heart.fill")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding()
            }
            .navigationTitle("菜品详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

private struct WeijianSubmitSheet: View {
    @ObservedObject var vm: WorkbenchViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var campus = "海淀"
    @State private var areaType = "校内食堂"
    @State private var location = ""
    @State private var price = ""
    @State private var desc = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section("菜品信息") {
                    TextField("菜名", text: $name)
                    Picker("校区", selection: $campus) {
                        Text("海淀").tag("海淀")
                        Text("沙河").tag("沙河")
                    }
                    TextField("区域（如：校内食堂 / 周边小店）", text: $areaType)
                    TextField("位置 / 窗口（如：学生食堂二楼）", text: $location)
                    TextField("人均价格（元，可选）", text: $price).keyboardType(.decimalPad)
                    TextField("推荐理由 / 避雷说明", text: $desc, axis: .vertical).lineLimit(3...5)
                }
            }
            .navigationTitle("投稿菜品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(busy ? "提交中..." : "提交") {
                        busy = true
                        Task {
                            do {
                                let req = WeijianClient.SubmitRequest(
                                    name: name,
                                    campus: campus,
                                    areaType: areaType,
                                    category: "正餐",
                                    location: location.isEmpty ? areaType : location,
                                    avgPrice: price,
                                    rating: 5,
                                    submitterName: "MU-WORKBENCH",
                                    description: desc
                                )
                                _ = try await WeijianClient.submitFood(req)
                                vm.showToast("投稿成功！")
                                await vm.loadWeijianList()
                                dismiss()
                            } catch {
                                vm.showToast(error.localizedDescription, isError: true)
                            }
                            busy = false
                        }
                    }
                    .disabled(busy || name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
