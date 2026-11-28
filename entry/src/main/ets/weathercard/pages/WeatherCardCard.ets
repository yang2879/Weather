let storage = new LocalStorage();

@Entry(storage)
@Component
struct WeatherCardCard {
  @LocalStorageProp('city') city: string = '定位中';
  @LocalStorageProp('temp') temp: string = '--';
  @LocalStorageProp('condition') condition: string = '--';
  @LocalStorageProp('aqi') aqi: string = '空气 --';
  @LocalStorageProp('updateTime') updateTime: string = '刚刚';

  build() {
    Column() {
      Row() {
        Text(this.city)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Blank()

        Text(this.updateTime)
          .fontSize(11)
          .fontColor('#E6FFFFFF')
      }
      .width('100%')
      .padding({ top: 16, left: 16, right: 16 })

      Row() {
        Row() {
          Text(this.temp)
            .fontSize(54)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          Text('°')
            .fontSize(26)
            .fontColor(Color.White)
            .margin({ top: -26 })
        }
        .alignItems(VerticalAlign.Top)

        Blank()

        Text(this.condition)
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .margin({ top: 16, right: 4 })
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
      .layoutWeight(1)

      Row() {
        Text(this.aqi)
          .fontSize(11)
          .fontColor(Color.White)
          .backgroundColor('#33FFFFFF')
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .borderRadius(12)
      }
      .width('100%')
      .padding({ left: 16, bottom: 16 })

    }
    .width('100%')
    .height('100%')
    .linearGradient({
      angle: 135,
      colors: [['#4A90E2', 0.0], ['#50E3C2', 1.0]]
    })
    .borderRadius(16)
    .onClick(() => {
      postCardAction(this, {
        action: 'router',
        abilityName: 'EntryAbility',
        params: {
          targetPage: 'pages/Index', // 拉起主界面
          city: this.city
        }
      });
    })
  }
}